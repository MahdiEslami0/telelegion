import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_config.dart';

/// A GitHub release newer than the running app.
class AppRelease {
  const AppRelease({
    required this.version,
    required this.tag,
    required this.notes,
    required this.pageUrl,
    required this.assets,
  });

  final String version;
  final String tag;
  final String notes;
  final String pageUrl;
  final List<ReleaseAsset> assets;
}

class ReleaseAsset {
  const ReleaseAsset(this.name, this.url, this.size);

  final String name;
  final String url;
  final int size;
}

enum InstallResult {
  /// The installer (or disk image) is open; the user finishes there.
  started,

  /// Android: the user must first allow installs from this app.
  needsPermission,

  /// No downloadable build for this platform — the release page was opened.
  openedReleasePage,
}

/// Release asset names, shared with the release scripts:
/// ```text
/// Telelegion-VERSION-android-ABI.apk, Telelegion-VERSION-android-universal.apk
/// Telelegion-VERSION-macos.dmg
/// Telelegion-VERSION-windows-x64-setup.exe
/// Telelegion-VERSION-ios-unsigned.ipa
/// ```
class UpdateService {
  UpdateService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const _channel = MethodChannel('telelegion/window');
  static const _dismissedKey = 'update_dismissed_tag';

  Future<String> currentVersion() async =>
      (await PackageInfo.fromPlatform()).version;

  /// Returns the latest release when it is newer than this build.
  /// [respectDismissed] hides a release the user chose to skip.
  Future<AppRelease?> check({bool respectDismissed = true}) async {
    if (kIsWeb) return null;
    final res = await _client
        .get(
          Uri.parse(AppConfig.latestReleaseApi),
          headers: const {'Accept': 'application/vnd.github+json'},
        )
        .timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) return null;

    final json = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    if (json['draft'] == true || json['prerelease'] == true) return null;
    final tag = json['tag_name'] as String? ?? '';
    final version = tag.replaceFirst(RegExp(r'^v'), '');
    if (compareVersions(version, await currentVersion()) <= 0) return null;

    if (respectDismissed) {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getString(_dismissedKey) == tag) return null;
    }

    return AppRelease(
      version: version,
      tag: tag,
      notes: (json['body'] as String? ?? '').trim(),
      pageUrl: json['html_url'] as String? ?? AppConfig.releasesPage,
      assets: [
        for (final a in (json['assets'] as List<dynamic>? ?? const []))
          ReleaseAsset(
            a['name'] as String,
            a['browser_download_url'] as String,
            (a['size'] as num?)?.toInt() ?? 0,
          ),
      ],
    );
  }

  Future<void> dismiss(AppRelease release) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_dismissedKey, release.tag);
  }

  /// Whether this platform installs updates itself (all but iOS).
  static bool get selfInstalls => switch (defaultTargetPlatform) {
    TargetPlatform.android ||
    TargetPlatform.macOS ||
    TargetPlatform.windows => true,
    _ => false,
  };

  /// The file this platform should download, or null (iOS: no self-install;
  /// elsewhere: the build for this platform isn't attached yet).
  Future<ReleaseAsset?> assetFor(AppRelease release) async {
    ReleaseAsset? bySuffix(String suffix) {
      for (final a in release.assets) {
        if (a.name.endsWith(suffix)) return a;
      }
      return null;
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        final abi = await _channel.invokeMethod<String>('primaryAbi');
        return (abi == null ? null : bySuffix('-android-$abi.apk')) ??
            bySuffix('-android-universal.apk');
      case TargetPlatform.macOS:
        return bySuffix('-macos.dmg');
      case TargetPlatform.windows:
        return bySuffix('-windows-x64-setup.exe');
      default:
        return null;
    }
  }

  /// Downloads the platform build (reporting 0..1 progress) and hands it to
  /// the system installer.
  Future<InstallResult> downloadAndInstall(
    AppRelease release, {
    ValueChanged<double>? onProgress,
  }) async {
    final asset = await assetFor(release);
    if (asset == null) {
      await launchUrl(
        Uri.parse(release.pageUrl),
        mode: LaunchMode.externalApplication,
      );
      return InstallResult.openedReleasePage;
    }

    final file = await _download(asset, onProgress);

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        final ok = await _channel.invokeMethod<bool>('installApk', {
          'path': file.path,
        });
        return ok == true
            ? InstallResult.started
            : InstallResult.needsPermission;
      case TargetPlatform.windows:
        // Inno Setup closes the running app itself and relaunches it.
        await Process.start(file.path, const [
          '/SILENT',
          '/CLOSEAPPLICATIONS',
          '/RESTARTAPPLICATIONS',
        ], mode: ProcessStartMode.detached);
        exit(0);
      default: // macOS: mount the disk image; the user drags the app over.
        await launchUrl(Uri.file(file.path));
        return InstallResult.started;
    }
  }

  Future<File> _download(
    ReleaseAsset asset,
    ValueChanged<double>? onProgress,
  ) async {
    final dir = Directory('${(await getTemporaryDirectory()).path}/updates');
    await dir.create(recursive: true);
    final file = File('${dir.path}/${asset.name}');
    if (await file.exists() && await file.length() == asset.size) {
      onProgress?.call(1);
      return file; // already downloaded earlier
    }

    final response = await _client.send(
      http.Request('GET', Uri.parse(asset.url)),
    );
    if (response.statusCode != 200) {
      throw HttpException('download failed (${response.statusCode})');
    }
    final total = response.contentLength ?? asset.size;
    final sink = file.openWrite();
    var received = 0;
    try {
      await for (final chunk in response.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) onProgress?.call(received / total);
      }
    } finally {
      await sink.close();
    }
    return file;
  }

  /// Semantic version compare on numeric parts: 1.10.0 > 1.9.3.
  static int compareVersions(String a, String b) {
    List<int> parts(String v) => v
        .split(RegExp(r'[.+-]'))
        .take(3)
        .map((p) => int.tryParse(p) ?? 0)
        .toList();
    final pa = parts(a), pb = parts(b);
    for (var i = 0; i < 3; i++) {
      final x = i < pa.length ? pa[i] : 0;
      final y = i < pb.length ? pb[i] : 0;
      if (x != y) return x.compareTo(y);
    }
    return 0;
  }
}
