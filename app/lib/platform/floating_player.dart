import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Floating ("picture-in-picture") playback.
///
/// * macOS — the app window itself becomes a small always-on-top video window
///   (see `enterMiniPlayer` in MainFlutterWindow.swift). Dragging is driven
///   from Flutter through [dragStart]/[dragUpdate].
/// * Android — the system picture-in-picture mode (see MainActivity.kt),
///   entered on demand or automatically when leaving the app mid-playback.
/// * iOS — not available: system PiP needs AVPlayer, and playback here runs
///   on mpv.
class FloatingPlayer {
  FloatingPlayer._() {
    if (_isAndroid) {
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'pipChanged') active.value = call.arguments == true;
      });
    }
  }

  static final FloatingPlayer instance = FloatingPlayer._();

  static const _channel = MethodChannel('telelegion/window');

  static bool get _isMacOS =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;
  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  bool get isSupported => _isMacOS || _isAndroid;

  /// Whether a floating player is showing right now.
  final ValueNotifier<bool> active = ValueNotifier(false);

  /// True when only the system draws controls (Android PiP has its own).
  bool get systemControls => _isAndroid;

  /// Returns false when the platform refused (e.g. PiP disabled for the app).
  Future<bool> enter() async {
    if (active.value) return true;
    try {
      if (_isMacOS) {
        await _channel.invokeMethod<void>('enterMiniPlayer');
        active.value = true;
        return true;
      }
      if (_isAndroid) {
        return await _channel.invokeMethod<bool>('enterPip') ?? false;
      }
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
    return false;
  }

  /// Back to the full window. Android PiP is closed by the user instead.
  Future<void> exit() async {
    if (!active.value || !_isMacOS) return;
    active.value = false;
    await _channel.invokeMethod<void>('exitMiniPlayer');
  }

  /// Android: float automatically when the user leaves the app.
  Future<void> setAutoEnter(bool enabled) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<void>('setAutoPip', enabled);
    } on MissingPluginException {
      // Older runner without PiP support.
    }
  }

  void dragStart() {
    if (_isMacOS) _channel.invokeMethod<void>('windowDragStart');
  }

  void dragUpdate() {
    if (_isMacOS) _channel.invokeMethod<void>('windowDragUpdate');
  }
}
