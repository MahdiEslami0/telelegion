import 'package:flutter/material.dart';

import '../services/app_settings.dart';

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
