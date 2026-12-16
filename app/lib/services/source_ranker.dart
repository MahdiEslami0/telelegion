import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/channel.dart';

/// Probes HLS sources in parallel, ranks by latency + bitrate + region.
class SourceRanker {
  SourceRanker({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const _cachePrefix = 'rank_v1_';
  static const _cacheTtl = Duration(hours: 6);

  Future<List<SourceProbeResult>> rank(
    Channel channel, {
    Duration timeout = const Duration(seconds: 4),
    void Function(SourceProbeResult result)? onProgress,
  }) async {
    final cached = await _readCache(channel.id);
    // The channel list can change remotely; a ranking for a different set of
    // URLs is stale even when it is younger than the TTL.
    final current = channel.sources.map((s) => s.url).toSet();
    final fresh =
        cached != null &&
        cached.isNotEmpty &&
        cached.length == current.length &&
        cached.every((r) => current.contains(r.source.url));
    if (fresh) {
      for (final r in cached) {
        onProgress?.call(r);
      }
      return cached;
    }

    final results = await Future.wait(
      channel.sources.map((s) async {
        final r = await _probe(s, timeout);
        onProgress?.call(r);
        return r;
      }),
    );

    results.sort((a, b) => a.score.compareTo(b.score));
    await _writeCache(channel.id, results);
    return results;
  }

  /// Quick starter order: Iran sources first, then the rest — no network wait.
  List<StreamSource> quickOrder(Channel channel) {
    final iran = channel.sources.where((s) => s.isIran).toList();
    final other = channel.sources.where((s) => !s.isIran).toList();
    if (iran.isEmpty) return List.of(channel.sources);
    return [...iran, ...other];
  }

  /// Ordered playable URLs: best first. Falls back to original order if all fail.
  Future<List<StreamSource>> orderedSources(Channel channel) async {
    final ranked = await rank(channel);
    final ok = ranked.where((r) => r.ok).map((r) => r.source).toList();
    if (ok.isNotEmpty) return ok;
    return channel.sources;
  }

  Future<void> invalidate(String channelId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_cachePrefix$channelId');
  }

  Future<SourceProbeResult> _probe(
    StreamSource source,
    Duration timeout,
  ) async {
    final sw = Stopwatch()..start();
    try {
      final uri = Uri.parse(source.url);
      final response = await _client
          .get(
            uri,
            headers: const {
              'User-Agent': 'Mozilla/5.0 (Telelegion/1.0) AppleWebKit/537.36 Chrome/120.0',
              'Accept': '*/*',
            },
          )
          .timeout(timeout);
      sw.stop();

      if (response.statusCode < 200 || response.statusCode >= 400) {
        return SourceProbeResult(
          source: source,
          ok: false,
          latencyMs: sw.elapsedMilliseconds,
          error: 'HTTP ${response.statusCode}',
        );
      }

      final body = utf8.decode(response.bodyBytes, allowMalformed: true);
      final looksHls =
          body.contains('#EXTM3U') ||
          body.contains('#EXT-X-') ||
          source.url.contains('.m3u8');
      if (!looksHls && body.trim().isEmpty) {
        return SourceProbeResult(
          source: source,
          ok: false,
          latencyMs: sw.elapsedMilliseconds,
          error: 'پاسخ خالی',
        );
      }

      final bandwidth = _maxBandwidthKbps(body);
      return SourceProbeResult(
        source: source,
        ok: true,
        latencyMs: sw.elapsedMilliseconds,
        bandwidthKbps: bandwidth,
      );
    } on TimeoutException {
      return SourceProbeResult(
        source: source,
        ok: false,
        latencyMs: timeout.inMilliseconds,
        error: 'تایم‌اوت',
      );
    } catch (e) {
      sw.stop();
      return SourceProbeResult(
        source: source,
        ok: false,
        latencyMs: sw.elapsedMilliseconds,
        error: e.toString(),
      );
    }
  }

  int? _maxBandwidthKbps(String playlist) {
    final re = RegExp(r'BANDWIDTH=(\d+)');
    var max = 0;
    for (final m in re.allMatches(playlist)) {
      final bps = int.tryParse(m.group(1) ?? '') ?? 0;
      if (bps > max) max = bps;
    }
    if (max <= 0) return null;
    return max ~/ 1000;
  }

  Future<List<SourceProbeResult>?> _readCache(String channelId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_cachePrefix$channelId');
    if (raw == null) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final ts = DateTime.fromMillisecondsSinceEpoch(map['ts'] as int);
      if (DateTime.now().difference(ts) > _cacheTtl) return null;
      final items = (map['items'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      return items.map((item) {
        return SourceProbeResult(
          source: StreamSource(
            url: item['url'] as String,
            label: item['label'] as String,
            region: item['region'] as String,
          ),
          ok: item['ok'] as bool,
          latencyMs: item['latencyMs'] as int,
          bandwidthKbps: item['bandwidthKbps'] as int?,
          error: item['error'] as String?,
        );
      }).toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeCache(
    String channelId,
    List<SourceProbeResult> results,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final payload = {
      'ts': DateTime.now().millisecondsSinceEpoch,
      'items': results
          .map(
            (r) => {
              'url': r.source.url,
              'label': r.source.label,
              'region': r.source.region,
              'ok': r.ok,
              'latencyMs': r.latencyMs,
              'bandwidthKbps': r.bandwidthKbps,
              'error': r.error,
            },
          )
          .toList(),
    };
    await prefs.setString('$_cachePrefix$channelId', jsonEncode(payload));
  }
}
