import 'package:flutter/material.dart';

import '../services/app_settings.dart';

const _modes = <(ThemeMode, IconData, String)>[
  (ThemeMode.system, Icons.brightness_auto_rounded, 'خودکار'),
  (ThemeMode.light, Icons.light_mode_rounded, 'روشن'),
  (ThemeMode.dark, Icons.dark_mode_rounded, 'تیره'),
];

/// Three-way segmented control — used in the navigation drawer footer.
class ThemeModeSegmented extends StatelessWidget {
  const ThemeModeSegmented({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    return SegmentedButton<ThemeMode>(
      showSelectedIcon: false,
      style: const ButtonStyle(
        visualDensity: VisualDensity.compact,
        padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 4)),
      ),
      segments: [
        for (final (mode, icon, label) in _modes)
          ButtonSegment(
            value: mode,
            icon: Icon(icon, size: 16),
            label: Text(label, maxLines: 1, softWrap: false),
          ),
      ],
      selected: {settings.themeMode},
      onSelectionChanged: (s) => settings.setThemeMode(s.first),
    );
  }
}

/// Icon button with a menu — used in the compact top app bar.
class ThemeModeMenuButton extends StatelessWidget {
  const ThemeModeMenuButton({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    final current = _modes.firstWhere((m) => m.$1 == settings.themeMode);
    return MenuAnchor(
      alignmentOffset: const Offset(0, 4),
      menuChildren: [
        for (final (mode, icon, label) in _modes)
          MenuItemButton(
            leadingIcon: Icon(icon),
            trailingIcon: mode == settings.themeMode
                ? const Icon(Icons.check_rounded)
                : null,
            onPressed: () => settings.setThemeMode(mode),
            child: Text(label),
          ),
      ],
      builder: (context, controller, _) => IconButton(
        tooltip: 'حالت نمایش',
        icon: Icon(current.$2),
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }
}

/// Heart toggle for a channel, backed by [AppSettings].
class FavoriteButton extends StatelessWidget {
  const FavoriteButton({
    super.key,
    required this.channelId,
    this.tonal = false,
    this.size,
  });

  final String channelId;
  final bool tonal;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    final fav = settings.isFavorite(channelId);
    final scheme = Theme.of(context).colorScheme;
    final icon = AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
      child: Icon(
        fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        key: ValueKey(fav),
        size: size,
        color: fav ? const Color(0xFFFF3D71) : null,
      ),
    );
    void toggle() {
      final added = settings.toggleFavorite(channelId);
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            width: 360,
            duration: const Duration(seconds: 2),
            content: Text(
              added ? 'به علاقه‌مندی‌ها اضافه شد' : 'از علاقه‌مندی‌ها حذف شد',
            ),
          ),
        );
    }

    final tooltip = fav ? 'حذف از علاقه‌مندی‌ها' : 'افزودن به علاقه‌مندی‌ها';
    if (tonal) {
      return IconButton.filledTonal(
        tooltip: tooltip,
        onPressed: toggle,
        icon: icon,
      );
    }
    return IconButton(
      tooltip: tooltip,
      onPressed: toggle,
      style: IconButton.styleFrom(
        backgroundColor: scheme.surfaceContainerLowest.withValues(alpha: 0.85),
        minimumSize: const Size(34, 34),
        fixedSize: const Size(34, 34),
        padding: EdgeInsets.zero,
      ),
      icon: icon,
    );
  }
}
