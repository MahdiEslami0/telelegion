import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_config.dart';
import '../models/category_meta.dart';
import '../services/app_settings.dart';
import 'update_prompt.dart';

const _modes = <(ThemeMode, IconData, String)>[
  (ThemeMode.system, Icons.brightness_auto_outlined, 'خودکار (مطابق سیستم)'),
  (ThemeMode.light, Icons.light_mode_outlined, 'روشن'),
  (ThemeMode.dark, Icons.dark_mode_outlined, 'تیره'),
];

Future<String>? _version;
Future<String> _appVersion() =>
    _version ??= PackageInfo.fromPlatform().then((i) => i.version);

/// A small Material 3 menu: appearance (as a submenu), update check and the
/// project page. [builder] draws the anchor that opens it.
class SettingsMenu extends StatefulWidget {
  const SettingsMenu({super.key, required this.builder, this.width = 248});

  final Widget Function(BuildContext context, bool open, VoidCallback toggle)
  builder;

  /// Menu width; the drawer passes its own width so both line up.
  final double width;

  @override
  State<SettingsMenu> createState() => _SettingsMenuState();
}

class _SettingsMenuState extends State<SettingsMenu> {
  final _controller = MenuController();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final settings = SettingsScope.of(context);

    final menuStyle = MenuStyle(
      backgroundColor: WidgetStatePropertyAll(scheme.surfaceContainerHigh),
      surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
      elevation: const WidgetStatePropertyAll(6),
      padding: const WidgetStatePropertyAll(EdgeInsets.all(6)),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    );
    final itemStyle = MenuItemButton.styleFrom(
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      textStyle: theme.textTheme.labelLarge,
    );

    return MenuAnchor(
      controller: _controller,
      alignmentOffset: const Offset(0, 6),
      onOpen: () => setState(() {}),
      onClose: () => setState(() {}),
      style: menuStyle,
      menuChildren: [
        // Sets the menu width (the panel sizes to its widest child).
        SizedBox(width: widget.width - 12),
        SubmenuButton(
          style: itemStyle,
          menuStyle: menuStyle.copyWith(
            minimumSize: const WidgetStatePropertyAll(Size(232, 0)),
          ),
          leadingIcon: const Icon(Icons.palette_outlined),
          menuChildren: [
            for (final (mode, icon, label) in _modes)
              MenuItemButton(
                style: itemStyle,
                leadingIcon: Icon(icon),
                trailingIcon: mode == settings.themeMode
                    ? Icon(Icons.check_rounded, color: scheme.primary)
                    : const SizedBox(width: 24),
                // Keep the menu open so the change can be seen and undone.
                closeOnActivate: false,
                onPressed: () => settings.setThemeMode(mode),
                child: Text(label),
              ),
          ],
          child: const Text('حالت نمایش'),
        ),
        MenuItemButton(
          style: itemStyle,
          leadingIcon: const Icon(Icons.system_update_outlined),
          // The anchor's context outlives the menu.
          onPressed: () => checkForUpdates(context, manual: true),
          child: const Text('بررسی به‌روزرسانی'),
        ),
        MenuItemButton(
          style: itemStyle,
          leadingIcon: const Icon(Icons.code_rounded),
          trailingIcon: const Icon(Icons.open_in_new_rounded, size: 18),
          onPressed: () => launchUrl(
            Uri.parse(
              'https://github.com/${AppConfig.githubOwner}/${AppConfig.githubRepo}',
            ),
            mode: LaunchMode.externalApplication,
          ),
          child: const Text('صفحه پروژه در گیت‌هاب'),
        ),
        const Divider(height: 13, indent: 14, endIndent: 14),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
          child: FutureBuilder<String>(
            future: _appVersion(),
            builder: (context, snap) => Text(
              snap.hasData
                  ? 'Telelegion · نسخه ${faDigits(snap.data!)}'
                  : 'Telelegion',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ],
      builder: (context, controller, _) => widget.builder(
        context,
        controller.isOpen,
        () => controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }
}

/// Drawer footer entry, styled like the category items above it.
class SettingsMenuTile extends StatelessWidget {
  const SettingsMenuTile({super.key, required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return SettingsMenu(
      width: width,
      builder: (context, open, toggle) {
        final fg = open ? scheme.onSecondaryContainer : scheme.onSurfaceVariant;
        return Material(
          color: open ? scheme.secondaryContainer : Colors.transparent,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: toggle,
            child: SizedBox(
              height: 52,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 16, end: 16),
                child: Row(
                  children: [
                    Icon(
                      open ? Icons.settings_rounded : Icons.settings_outlined,
                      size: 22,
                      color: fg,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'تنظیمات',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: fg,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Icon(Icons.unfold_more_rounded, size: 20, color: fg),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Compact top app bar: icon button that opens [SettingsMenu].
class SettingsMenuButton extends StatelessWidget {
  const SettingsMenuButton({super.key});

  @override
  Widget build(BuildContext context) {
    return SettingsMenu(
      builder: (context, open, toggle) => IconButton(
        tooltip: 'تنظیمات',
        isSelected: open,
        onPressed: toggle,
        icon: const Icon(Icons.settings_outlined),
        selectedIcon: const Icon(Icons.settings_rounded),
      ),
    );
  }
}
