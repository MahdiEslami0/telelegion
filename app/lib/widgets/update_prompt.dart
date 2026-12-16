import 'package:flutter/material.dart';

import '../models/category_meta.dart';
import '../services/update_service.dart';

final _service = UpdateService();
bool _checking = false;

/// Checks GitHub for a newer release and walks the user through installing
/// it. [manual] reports "up to date" / errors instead of staying silent.
Future<void> checkForUpdates(
  BuildContext context, {
  bool manual = false,
}) async {
  if (_checking) return;
  _checking = true;
  final messenger = ScaffoldMessenger.maybeOf(context);
  void say(String text) => messenger?.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      width: 380,
      content: Text(text),
    ),
  );

  try {
    final release = await _service.check(respectDismissed: !manual);
    if (!context.mounted) return;
    if (release == null) {
      if (manual) say('شما آخرین نسخه را دارید');
      return;
    }
    await _showUpdateDialog(context, release, say, manual: manual);
  } catch (_) {
    if (manual) say('بررسی به‌روزرسانی ناموفق بود — اتصال را بررسی کنید');
  } finally {
    _checking = false;
  }
}

Future<void> _showUpdateDialog(
  BuildContext context,
  AppRelease release,
  void Function(String) say, {
  required bool manual,
}) async {
  final asset = await _service.assetFor(release);
  if (!context.mounted) return;
  // A release can be visible before this platform's file is attached (the
  // Windows build is uploaded by CI). Sending people to GitHub then would
  // skip the in-app install, so wait for the file instead: automatic checks
  // stay quiet and the next launch offers the update.
  if (asset == null && UpdateService.selfInstalls) {
    if (manual) {
      say(
        'نسخه ${faDigits(release.version)} منتشر شده و فایل این سیستم در حال '
        'آماده‌سازی است — چند دقیقه دیگر دوباره امتحان کنید',
      );
    }
    return;
  }
  final canInstall = asset != null;

  final choice = await showDialog<String>(
    context: context,
    builder: (context) {
      final theme = Theme.of(context);
      return AlertDialog(
        icon: const Icon(Icons.system_update_rounded),
        title: Text('نسخه ${faDigits(release.version)} آماده است'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420, maxHeight: 260),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  canInstall
                      ? 'نسخه جدید دانلود و مستقیم نصب می‌شود'
                            '${asset.size > 0 ? ' (${faDigits((asset.size / 1048576).toStringAsFixed(0))} مگابایت)' : ''}.'
                      : 'نسخه جدید از صفحه انتشار در گیت‌هاب در دسترس است.',
                  style: theme.textTheme.bodyMedium,
                ),
                if (release.notes.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    // Release notes are written in English.
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        release.notes,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 'skip'),
            child: const Text('رد کردن این نسخه'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('بعداً'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(context, 'install'),
            icon: Icon(
              canInstall ? Icons.download_rounded : Icons.open_in_new_rounded,
            ),
            label: Text(canInstall ? 'به‌روزرسانی' : 'دانلود'),
          ),
        ],
      );
    },
  );

  if (choice == 'skip') {
    await _service.dismiss(release);
    return;
  }
  if (choice != 'install' || !context.mounted) return;

  final progress = ValueNotifier<double?>(null);
  final navigator = Navigator.of(context);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => PopScope(
      canPop: false,
      child: AlertDialog(
        title: const Text('در حال دانلود به‌روزرسانی'),
        content: ValueListenableBuilder<double?>(
          valueListenable: progress,
          builder: (context, value, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinearProgressIndicator(value: value),
              const SizedBox(height: 12),
              Text(
                value == null ? 'شروع…' : '${faDigits((value * 100).round())}٪',
              ),
            ],
          ),
        ),
      ),
    ),
  );

  try {
    final result = await _service.downloadAndInstall(
      release,
      onProgress: (v) => progress.value = v,
    );
    navigator.pop();
    switch (result) {
      case InstallResult.needsPermission:
        say(
          'اجازه نصب از این برنامه را بدهید، سپس دوباره «به‌روزرسانی» را بزنید',
        );
      case InstallResult.started:
      case InstallResult.openedReleasePage:
        break;
    }
  } catch (_) {
    navigator.pop();
    say('دانلود به‌روزرسانی ناموفق بود');
  } finally {
    progress.dispose();
  }
}

/// "Version x · Check for updates" — used in the navigation drawer footer.
class VersionAndUpdateRow extends StatelessWidget {
  const VersionAndUpdateRow({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: FutureBuilder<String>(
            future: _service.currentVersion(),
            builder: (context, snap) => Text(
              snap.hasData ? 'نسخه ${faDigits(snap.data!)}' : '',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
        TextButton.icon(
          onPressed: () => checkForUpdates(context, manual: true),
          icon: const Icon(Icons.system_update_rounded, size: 18),
          label: const Text('بررسی به‌روزرسانی'),
        ),
      ],
    );
  }
}
