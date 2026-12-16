import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../models/channel.dart';
import '../platform/floating_player.dart';
import '../platform/fullscreen.dart';
import '../services/app_settings.dart';
import '../services/source_racer.dart';
import '../models/category_meta.dart';
import '../theme/app_theme.dart';
import '../widgets/channel_logo.dart';
import '../widgets/theme_mode_switch.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key, required this.channel});

  final Channel channel;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late final Player _player;
  late final VideoController _controller;
  late ChannelRace _race;

  StreamSource? _active;

  /// Sources tried since the last manual choice, so failover moves on.
  final _tried = <String>{};
  bool _ranking = true;
  bool _buffering = true;
  bool _playing = false;
  String _status = 'شروع پخش…';
  bool _showChrome = true;
  bool _switching = false;
  DateTime _lastFailover = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _chromeTimer;
  StreamSubscription<bool>? _bufferingSub;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<String>? _errorSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<int?>? _widthSub;
  int _stallTicks = 0;

  /// True once the current source shows a frame or its clock moves.
  bool _started = false;

  /// Fails over when a source opens but never starts.
  Timer? _startWatchdog;
  static const _startTimeout = Duration(seconds: 10);

  @override
  void initState() {
    super.initState();
    _floating.active.addListener(_onFloatingChanged);
    _fullscreen.active.addListener(_onFullscreenChanged);
    FocusManager.instance.addListener(_onFocusMoved);
    _player = Player(
      configuration: const PlayerConfiguration(
        bufferSize: 64 * 1024 * 1024,
        title: 'Telelegion',
        ready: null,
      ),
    );
    _controller = VideoController(
      _player,
      configuration: const VideoControllerConfiguration(
        enableHardwareAcceleration: true,
      ),
    );

    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
      DeviceOrientation.portraitUp,
    ]);

    _bufferingSub = _player.stream.buffering.listen((b) {
      if (!mounted) return;
      setState(() => _buffering = b);
      if (!b) _stallTicks = 0;
    });
    _playingSub = _player.stream.playing.listen((p) {
      if (!mounted) return;
      setState(() => _playing = p);
      _floating.setAutoEnter(p);
    });
    _errorSub = _player.stream.error.listen((error) {
      if (!mounted || error.trim().isEmpty) return;
      _failover(reason: 'خطای پخش');
    });
    _widthSub = _player.stream.width.listen((w) {
      if ((w ?? 0) > 0) _markStarted();
    });
    _posSub = _player.stream.position.listen((position) {
      if (position > Duration.zero) _markStarted();
      // Detect prolonged stall while supposedly playing.
      if (_playing && _buffering) {
        _stallTicks++;
        if (_stallTicks > 25) {
          _stallTicks = 0;
          _failover(reason: 'استال بافر');
        }
      } else {
        _stallTicks = 0;
      }
    });

    _tuneForLiveStart();
    _boot();
  }

  /// mpv settings for live TV (on top of media_kit's defaults): give up on a
  /// broken segment sooner, so failover reaches the next source quickly.
  Future<void> _tuneForLiveStart() async {
    final native = _player.platform;
    if (native is! NativePlayer) return;
    await native.setProperty(
      'demuxer-lavf-o',
      [
        'seg_max_retry=2',
        'strict=experimental',
        'allowed_extensions=ALL',
        'protocol_whitelist=[udp,rtp,tcp,tls,data,file,http,https,crypto]',
      ].join(','),
    );
  }

  void _markStarted() {
    if (_started || !mounted) return;
    _started = true;
    _startWatchdog?.cancel();
  }

  /// Races every source at once and plays the first that answers.
  Future<void> _boot({bool fresh = false}) async {
    _race = SourceRacer.instance.race(widget.channel, fresh: fresh);
    _race.changes.addListener(_onRaceProgress);
    final race = _race;
    _tried.clear();
    setState(() {
      _ranking = !race.finished;
      _status = widget.channel.sources.length > 1
          ? 'یافتن سریع‌ترین سورس…'
          : 'اتصال…';
    });

    final winner = await race.winner.timeout(
      const Duration(seconds: 8),
      onTimeout: () => null,
    );
    if (!mounted || race != _race) return;
    // No source answered the race: let the player try them anyway (it may
    // reach what a probe could not).
    await _play(winner?.source ?? race.order.first);
  }

  void _onRaceProgress() {
    if (!mounted) return;
    setState(() => _ranking = !_race.finished);
  }

  List<StreamSource> get _ordered => _race.order;

  Future<void> _play(StreamSource source) async {
    _tried.add(source.url);
    _started = false;
    _stallTicks = 0;
    _startWatchdog?.cancel();
    setState(() {
      _active = source;
      _buffering = true;
      _status = 'اتصال · ${source.label}';
      _switching = true;
    });

    final url = _race.resultFor(source)?.playUrl ?? source.url;
    try {
      await _player.open(Media(url, httpHeaders: streamHeaders), play: true);
      await _player.setVolume(100);
      if (!mounted) return;
      setState(() {
        _switching = false;
        _status = 'زنده · ${source.label}';
      });
      _startWatchdog = Timer(_startTimeout, () {
        if (!_started) _failover(reason: 'شروع نشد');
      });
      _bumpChrome();
    } catch (_) {
      setState(() => _switching = false);
      await _failover(reason: 'باز نشد');
    }
  }

  Future<void> _failover({required String reason}) async {
    final now = DateTime.now();
    if (now.difference(_lastFailover) < const Duration(seconds: 2)) return;
    if (_switching) return;
    _lastFailover = now;

    final next = _ordered.where((s) => !_tried.contains(s.url)).firstOrNull;
    if (next == null) {
      _startWatchdog?.cancel();
      setState(() => _status = 'پخش ناموفق — همه سورس‌ها امتحان شدند');
      return;
    }
    setState(() => _status = '$reason — سورس بعدی…');
    await _play(next);
  }

  /// "Test again" in the sources sheet: a fresh race, fastest source wins.
  Future<void> _refreshRanking() async {
    _race.changes.removeListener(_onRaceProgress);
    await _boot(fresh: true);
  }

  /// Bumped on every state change so the sources sheet can rebuild live.
  final _rev = ValueNotifier<int>(0);

  @override
  void setState(VoidCallback fn) {
    if (!mounted) return;
    super.setState(fn);
    _rev.value++;
  }

  void _bumpChrome() {
    if (!_showChrome) setState(() => _showChrome = true);
    _chromeTimer?.cancel();
    _chromeTimer = Timer(const Duration(seconds: 4), () {
      if (!mounted || !_playing) return;
      setState(() => _showChrome = false);
    });
  }

  @override
  void dispose() {
    _chromeTimer?.cancel();
    _bufferingSub?.cancel();
    _playingSub?.cancel();
    _errorSub?.cancel();
    _posSub?.cancel();
    _widthSub?.cancel();
    _startWatchdog?.cancel();
    _race.changes.removeListener(_onRaceProgress);
    _floating.active.removeListener(_onFloatingChanged);
    _fullscreen.active.removeListener(_onFullscreenChanged);
    FocusManager.instance.removeListener(_onFocusMoved);
    _floating.setAutoEnter(false);
    _floating.exit();
    // Leaving the channel ends the full screen the player started (one the
    // user set up before opening the channel stays).
    if (_playerMadeFullscreen && _fullscreen.active.value) {
      _fullscreen.setWindow(false);
    }
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _player.dispose();
    _rev.dispose();
    super.dispose();
  }

  SourceProbeResult? _probeFor(StreamSource s) => _race.resultFor(s);

  Future<void> _showSources() async {
    _chromeTimer?.cancel();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => ValueListenableBuilder<int>(
        valueListenable: _rev,
        builder: (context, _, _) => _SourcesSheet(
          sources: _ordered,
          active: _active,
          ranking: _ranking,
          probeFor: _probeFor,
          onSelect: (i) {
            Navigator.of(context).pop();
            _tried.clear();
            _play(_ordered[i]);
          },
          onRetest: () {
            Navigator.of(context).pop();
            _refreshRanking();
          },
        ),
      ),
    );
    _bumpChrome();
  }

  // ─── Floating playback ───────────────────────────────────────────────────

  final _floating = FloatingPlayer.instance;
  bool get _isFloating => _floating.active.value;

  /// Moving focus with a remote counts as activity: keep the controls up.
  void _onFocusMoved() {
    if (_showChrome && mounted) _bumpChrome();
  }

  void _onFloatingChanged() {
    _chromeTimer?.cancel();
    // The mini player starts clean; hovering brings its controls back.
    setState(() => _showChrome = !_isFloating);
  }

  Future<void> _enterFloating() async {
    final ok = await _floating.enter();
    if (ok || !mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(
        behavior: SnackBarBehavior.floating,
        width: 360,
        content: Text('پخش شناور روی این دستگاه فعال نیست'),
      ),
    );
  }

  Future<void> _toggleFloating() =>
      _isFloating ? _floating.exit() : _enterFloating();

  Future<void> _closeFromFloating() async {
    await _floating.exit();
    if (mounted) Navigator.of(context).maybePop();
  }

  // ─── Full screen ─────────────────────────────────────────────────────────

  final _fullscreen = AppFullscreen.instance;

  /// Whether the desktop full screen was started from this player.
  bool _playerMadeFullscreen = false;

  void _onFullscreenChanged() {
    if (!_fullscreen.active.value) _playerMadeFullscreen = false;
    setState(() {});
  }

  void _toggleFullscreen() {
    if (_isFloating || !_fullscreen.isAvailable(context)) return;
    final enter = !_fullscreen.isOn(context);
    if (AppFullscreen.isWindowBased) {
      _playerMadeFullscreen = enter;
      _fullscreen.setWindow(enter);
    } else {
      _fullscreen.setPhoneLandscape(enter);
    }
    _bumpChrome();
  }

  void _escape() {
    if (_isFloating) {
      _floating.exit();
    } else if (AppFullscreen.isWindowBased && _fullscreen.active.value) {
      _fullscreen.setWindow(false);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _toggleChrome() {
    if (_showChrome) {
      _chromeTimer?.cancel();
      setState(() => _showChrome = false);
    } else {
      _bumpChrome();
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = buildAppTheme(Brightness.dark);
    final floating = _isFloating;
    final systemControls = floating && _floating.systemControls;
    final canFullscreen = _fullscreen.isAvailable(context);

    return Theme(
      data: dark,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.space): () {
            _player.playOrPause();
            _bumpChrome();
          },
          const SingleActivator(LogicalKeyboardKey.escape): _escape,
          const SingleActivator(LogicalKeyboardKey.keyN): () =>
              _failover(reason: 'تعویض دستی'),
          const SingleActivator(LogicalKeyboardKey.keyS): _showSources,
          if (canFullscreen)
            const SingleActivator(LogicalKeyboardKey.keyF): _toggleFullscreen,
          const SingleActivator(LogicalKeyboardKey.keyL): () =>
              SettingsScope.read(context).toggleFavorite(widget.channel.id),
          if (_floating.isSupported)
            const SingleActivator(LogicalKeyboardKey.keyP): _toggleFloating,
        },
        child: Focus(
          autofocus: true,
          // TV remote / keyboard: while the controls are hidden, the first
          // arrow or OK press only reveals them.
          onKeyEvent: (node, event) {
            if (_showChrome || floating || event is! KeyDownEvent) {
              return KeyEventResult.ignored;
            }
            final reveal = {
              LogicalKeyboardKey.arrowUp,
              LogicalKeyboardKey.arrowDown,
              LogicalKeyboardKey.arrowLeft,
              LogicalKeyboardKey.arrowRight,
              LogicalKeyboardKey.select,
              LogicalKeyboardKey.enter,
            };
            if (!reveal.contains(event.logicalKey)) {
              return KeyEventResult.ignored;
            }
            _bumpChrome();
            return KeyEventResult.handled;
          },
          child: Scaffold(
            backgroundColor: Colors.black,
            body: MouseRegion(
              cursor: _showChrome || floating
                  ? MouseCursor.defer
                  : SystemMouseCursors.none,
              onHover: (_) => _bumpChrome(),
              onExit: floating
                  ? (_) {
                      _chromeTimer?.cancel();
                      setState(() => _showChrome = false);
                    }
                  : null,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: systemControls ? null : _toggleChrome,
                // Double-click: full screen on desktop (as in most video
                // players), play/pause on touch screens.
                onDoubleTap: floating
                    ? _floating.exit
                    : AppFullscreen.isWindowBased
                    ? _toggleFullscreen
                    : () => _player.playOrPause(),
                // In the mini player the whole video moves the window.
                onPanStart: floating ? (_) => _floating.dragStart() : null,
                onPanUpdate: floating ? (_) => _floating.dragUpdate() : null,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Kept first and unconditional so the video texture
                    // survives switching between full and floating layouts.
                    Center(
                      child: Video(
                        controller: _controller,
                        controls: NoVideoControls,
                        fill: Colors.black,
                        wakelock: true,
                      ),
                    ),
                    if (_buffering || _switching)
                      Center(
                        child: floating
                            ? const SizedBox(
                                width: 28,
                                height: 28,
                                child: CircularProgressIndicator(
                                  strokeWidth: 3,
                                ),
                              )
                            : _BufferingIndicator(
                                label: _switching
                                    ? 'در حال اتصال'
                                    : 'در حال بافر',
                              ),
                      ),
                    if (!systemControls)
                      ExcludeFocus(
                        excluding: !_showChrome,
                        child: IgnorePointer(
                          ignoring: !_showChrome,
                          child: AnimatedOpacity(
                            opacity: _showChrome ? 1 : 0,
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            child: floating
                                ? _MiniOverlay(
                                    channel: widget.channel,
                                    playing: _playing,
                                    onTogglePlay: () => _player.playOrPause(),
                                    onExpand: _floating.exit,
                                    onClose: _closeFromFloating,
                                  )
                                : Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      _TopBar(
                                        channel: widget.channel,
                                        status: _status,
                                        ranking: _ranking,
                                        onBack: () =>
                                            Navigator.of(context).maybePop(),
                                        onFloat: _floating.isSupported
                                            ? _enterFloating
                                            : null,
                                      ),
                                      _BottomBar(
                                        active: _active,
                                        activeIndex: _active == null
                                            ? 0
                                            : _ordered
                                                  .indexWhere(
                                                    (s) =>
                                                        s.url == _active!.url,
                                                  )
                                                  .clamp(0, 99),
                                        sourceCount: _ordered.length,
                                        probe: _active == null
                                            ? null
                                            : _probeFor(_active!),
                                        playing: _playing,
                                        onTogglePlay: () {
                                          _player.playOrPause();
                                          _bumpChrome();
                                        },
                                        onNext: () =>
                                            _failover(reason: 'تعویض دستی'),
                                        onSources: _showSources,
                                        fullscreen: canFullscreen
                                            ? _fullscreen.isOn(context)
                                            : null,
                                        onFullscreen: _toggleFullscreen,
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Floating mini player overlay ───────────────────────────────────────────

class _MiniOverlay extends StatelessWidget {
  const _MiniOverlay({
    required this.channel,
    required this.playing,
    required this.onTogglePlay,
    required this.onExpand,
    required this.onClose,
  });

  final Channel channel;
  final bool playing;
  final VoidCallback onTogglePlay;
  final VoidCallback onExpand;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = IconButton.styleFrom(
      foregroundColor: Colors.white,
      backgroundColor: Colors.black.withValues(alpha: 0.45),
      minimumSize: const Size(32, 32),
      fixedSize: const Size(32, 32),
      padding: EdgeInsets.zero,
      iconSize: 18,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: 0.55),
            Colors.black.withValues(alpha: 0.1),
            Colors.black.withValues(alpha: 0.6),
          ],
        ),
      ),
      child: Stack(
        children: [
          PositionedDirectional(
            top: 8,
            start: 8,
            child: Row(
              children: [
                IconButton(
                  tooltip: 'بستن',
                  style: small,
                  onPressed: onClose,
                  icon: const Icon(Icons.close_rounded),
                ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: 'بازگشت به پنجره کامل (Esc)',
                  style: small,
                  onPressed: onExpand,
                  icon: const Icon(Icons.open_in_full_rounded),
                ),
              ],
            ),
          ),
          Center(
            child: IconButton.filled(
              iconSize: 30,
              style: IconButton.styleFrom(minimumSize: const Size(56, 56)),
              onPressed: onTogglePlay,
              icon: Icon(
                playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
              ),
            ),
          ),
          PositionedDirectional(
            start: 12,
            end: 12,
            bottom: 10,
            child: Row(
              children: [
                const _LiveDot(),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    channel.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Overlay chrome ─────────────────────────────────────────────────────────

class _Scrim extends StatelessWidget {
  const _Scrim({required this.top, required this.child});

  final bool top;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: top ? Alignment.topCenter : Alignment.bottomCenter,
          end: top ? Alignment.bottomCenter : Alignment.topCenter,
          colors: [
            Colors.black.withValues(alpha: 0.78),
            Colors.black.withValues(alpha: 0.35),
            Colors.transparent,
          ],
          stops: const [0, 0.6, 1],
        ),
      ),
      child: child,
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.channel,
    required this.status,
    required this.ranking,
    required this.onBack,
    this.onFloat,
  });

  final Channel channel;
  final String status;
  final bool ranking;
  final VoidCallback onBack;
  final VoidCallback? onFloat;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: Alignment.topCenter,
      child: _Scrim(
        top: true,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
            child: Row(
              children: [
                IconButton.filledTonal(
                  tooltip: 'بازگشت (Esc)',
                  onPressed: onBack,
                  icon: const BackButtonIcon(),
                ),
                const SizedBox(width: 16),
                ChannelLogo(channel: channel, size: 44, radius: 12),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        channel.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        channel.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                _StatusChip(status: status, ranking: ranking),
                const SizedBox(width: 8),
                FavoriteButton(channelId: channel.id, tonal: true),
                if (onFloat != null) ...[
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'پخش شناور (P)',
                    onPressed: onFloat,
                    icon: const Icon(Icons.picture_in_picture_alt_rounded),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status, required this.ranking});

  final String status;
  final bool ranking;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (ranking)
              SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: scheme.primary,
                ),
              )
            else
              const _LiveDot(),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                status,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveDot extends StatelessWidget {
  const _LiveDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: liveRed,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: liveRed.withValues(alpha: 0.6), blurRadius: 6),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.active,
    required this.activeIndex,
    required this.sourceCount,
    required this.probe,
    required this.playing,
    required this.onTogglePlay,
    required this.onNext,
    required this.onSources,
    required this.fullscreen,
    required this.onFullscreen,
  });

  final StreamSource? active;
  final int activeIndex;
  final int sourceCount;
  final SourceProbeResult? probe;
  final bool playing;
  final VoidCallback onTogglePlay;
  final VoidCallback onNext;
  final VoidCallback onSources;

  /// Null where the platform has no full-screen control.
  final bool? fullscreen;
  final VoidCallback onFullscreen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final compact = context.windowSize == WindowSize.compact;
    final info = active == null
        ? '—'
        : '${active!.label} · ${regionLabel(active!.region)}'
              '${probe?.ok == true ? ' · ${faDigits(probe!.latencyMs)}ms' : ''}';

    return Align(
      alignment: Alignment.bottomCenter,
      child: _Scrim(
        top: false,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 48, 16, 16),
            child: Row(
              children: [
                IconButton.filled(
                  tooltip: playing ? 'توقف (Space)' : 'پخش (Space)',
                  iconSize: 32,
                  style: IconButton.styleFrom(minimumSize: const Size(64, 64)),
                  onPressed: onTogglePlay,
                  icon: Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          const _LiveDot(),
                          const SizedBox(width: 6),
                          Text(
                            'پخش زنده',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        info,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                if (sourceCount > 1) ...[
                  if (compact)
                    IconButton.filledTonal(
                      tooltip: 'سورس بعدی (N)',
                      onPressed: onNext,
                      icon: const Icon(Icons.skip_next_rounded),
                    )
                  else
                    FilledButton.tonalIcon(
                      onPressed: onNext,
                      icon: const Icon(Icons.skip_next_rounded),
                      label: const Text('سورس بعدی'),
                    ),
                  const SizedBox(width: 8),
                ],
                compact
                    ? IconButton.filledTonal(
                        tooltip: 'سورس‌ها (S)',
                        onPressed: onSources,
                        icon: const Icon(Icons.cell_tower_rounded),
                      )
                    : OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white38),
                        ),
                        onPressed: onSources,
                        icon: const Icon(Icons.cell_tower_rounded),
                        label: Text(
                          'سورس ${faDigits(activeIndex + 1)} از ${faDigits(sourceCount)}',
                        ),
                      ),
                if (fullscreen != null) ...[
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: fullscreen!
                        ? 'خروج از تمام‌صفحه (F)'
                        : 'تمام‌صفحه (F)',
                    onPressed: onFullscreen,
                    icon: Icon(
                      fullscreen!
                          ? Icons.fullscreen_exit_rounded
                          : Icons.fullscreen_rounded,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BufferingIndicator extends StatelessWidget {
  const _BufferingIndicator({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 36,
            height: 36,
            child: CircularProgressIndicator(strokeWidth: 3.5),
          ),
          const SizedBox(height: 12),
          Text(label, style: theme.textTheme.labelLarge),
        ],
      ),
    );
  }
}

// ─── Sources sheet ──────────────────────────────────────────────────────────

class _SourcesSheet extends StatelessWidget {
  const _SourcesSheet({
    required this.sources,
    required this.active,
    required this.ranking,
    required this.probeFor,
    required this.onSelect,
    required this.onRetest,
  });

  final List<StreamSource> sources;
  final StreamSource? active;
  final bool ranking;
  final SourceProbeResult? Function(StreamSource) probeFor;
  final ValueChanged<int> onSelect;
  final VoidCallback onRetest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.7;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('سورس‌های پخش', style: theme.textTheme.titleLarge),
                      Text(
                        ranking
                            ? 'در حال سنجش سرعت سورس‌ها…'
                            : 'همه همزمان تست شدند · سریع‌ترین اول',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: ranking ? null : onRetest,
                  icon: const Icon(Icons.speed_rounded),
                  label: const Text('تست مجدد'),
                ),
              ],
            ),
          ),
          if (ranking) const LinearProgressIndicator(),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
              itemCount: sources.length,
              itemBuilder: (context, i) {
                final s = sources[i];
                final selected = active?.url == s.url;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: ListTile(
                    selected: selected,
                    selectedTileColor: theme.colorScheme.secondaryContainer,
                    selectedColor: theme.colorScheme.onSecondaryContainer,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    leading: CircleAvatar(
                      radius: 18,
                      backgroundColor: selected
                          ? theme.colorScheme.primary
                          : theme.colorScheme.surfaceContainerHighest,
                      foregroundColor: selected
                          ? theme.colorScheme.onPrimary
                          : theme.colorScheme.onSurfaceVariant,
                      child: selected
                          ? const Icon(Icons.play_arrow_rounded, size: 20)
                          : Text(faDigits(i + 1)),
                    ),
                    title: Text(s.label),
                    subtitle: Text(regionLabel(s.region)),
                    trailing: _ProbeBadge(probe: probeFor(s), ranking: ranking),
                    onTap: () => onSelect(i),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ProbeBadge extends StatelessWidget {
  const _ProbeBadge({required this.probe, required this.ranking});

  final SourceProbeResult? probe;
  final bool ranking;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final p = probe;
    if (p == null) {
      return ranking
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const SizedBox.shrink();
    }

    final (Color bg, Color fg, String text) = !p.ok
        ? (scheme.errorContainer, scheme.onErrorContainer, 'ناموفق')
        : p.latencyMs < 400
        // Tertiary is the green-leaning role in this palette: fast.
        ? (
            scheme.tertiaryContainer,
            scheme.onTertiaryContainer,
            '${faDigits(p.latencyMs)}ms',
          )
        : p.latencyMs < 1000
        ? (
            scheme.primaryContainer,
            scheme.onPrimaryContainer,
            '${faDigits(p.latencyMs)}ms',
          )
        : (
            scheme.surfaceContainerHighest,
            scheme.onSurfaceVariant,
            '${faDigits(p.latencyMs)}ms',
          );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: theme.textTheme.labelMedium?.copyWith(color: fg),
      ),
    );
  }
}
