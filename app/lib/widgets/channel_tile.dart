import 'dart:async';

import 'package:flutter/material.dart';

import '../models/category_meta.dart';
import '../models/channel.dart';
import '../services/source_racer.dart';
import 'channel_logo.dart';
import 'theme_mode_switch.dart';

/// Filled M3 card used in the channel grid.
class ChannelCard extends StatefulWidget {
  const ChannelCard({super.key, required this.channel, required this.onTap});

  final Channel channel;
  final VoidCallback onTap;

  @override
  State<ChannelCard> createState() => _ChannelCardState();
}

class _ChannelCardState extends State<ChannelCard> {
  /// Keyboard / TV-remote focus: shown as a primary outline and a slight lift,
  /// since the default 10% focus overlay is invisible from a sofa.
  bool _focused = false;

  Timer? _prewarm;

  /// Resting the pointer (or TV focus) on a card starts the source race, so
  /// the channel is usually ready by the time it is opened. The short delay
  /// skips cards merely passed over.
  void _schedulePrewarm(
    bool active, {
    Duration delay = const Duration(milliseconds: 150),
  }) {
    _prewarm?.cancel();
    if (!active) return;
    _prewarm = Timer(delay, () => SourceRacer.instance.prewarm(widget.channel));
  }

  @override
  void dispose() {
    _prewarm?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final channel = widget.channel;

    return AnimatedScale(
      scale: _focused ? 1.04 : 1,
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: _focused
              ? BorderSide(color: scheme.primary, width: 3)
              : BorderSide.none,
        ),
        child: InkWell(
          onTap: widget.onTap,
          onTapDown: (_) => SourceRacer.instance.prewarm(widget.channel),
          onHover: _schedulePrewarm,
          onFocusChange: (f) {
            setState(() => _focused = f);
            _schedulePrewarm(f, delay: const Duration(milliseconds: 300));
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Stack(
                      children: [
                        Center(
                          child: ChannelLogo(
                            channel: channel,
                            size: 76,
                            radius: 18,
                          ),
                        ),
                        PositionedDirectional(
                          top: 8,
                          start: 8,
                          child: _SourcesBadge(count: channel.sources.length),
                        ),
                        PositionedDirectional(
                          top: 4,
                          end: 4,
                          child: FavoriteButton(
                            channelId: channel.id,
                            size: 18,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      channel.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      channel.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SourcesBadge extends StatelessWidget {
  const _SourcesBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: '${faDigits(count)} سورس پخش',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cell_tower_rounded, size: 14, color: scheme.primary),
            const SizedBox(width: 4),
            Text(
              faDigits(count),
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: scheme.onSurface),
            ),
          ],
        ),
      ),
    );
  }
}
