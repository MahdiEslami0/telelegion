import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Full-screen playback, per platform:
///
/// * macOS — the native full-screen Space (`toggleFullScreen`). Changes made
///   with the green title-bar button are reported back through `changed`.
/// * Windows — a borderless window covering the monitor
///   (see `SetFullscreen` in windows/runner/flutter_window.cpp).
/// * Phones — rotating to landscape; the player already hides the system
///   bars. Tablets and TVs show the video edge to edge anyway, so they get
///   no full-screen control.
class AppFullscreen {
  AppFullscreen._();

  static final AppFullscreen instance = AppFullscreen._();

  static const _channel = MethodChannel('telelegion/fullscreen');

  static bool get isWindowBased =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.windows);

  static bool get _isMobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Desktop only: whether the window is full screen right now.
  final ValueNotifier<bool> active = ValueNotifier(false);

  bool _television = false;

  /// Reads the starting state; call once before `runApp`.
  Future<void> init() async {
    try {
      if (isWindowBased) {
        _channel.setMethodCallHandler((call) async {
          if (call.method == 'changed') active.value = call.arguments == true;
        });
        active.value = await _channel.invokeMethod<bool>('get') ?? false;
      } else if (defaultTargetPlatform == TargetPlatform.android && !kIsWeb) {
        _television =
            await const MethodChannel('telelegion/window')
                .invokeMethod<bool>('isTelevision') ??
            false;
      }
    } on MissingPluginException {
      // Runner without the native side: full screen just stays unavailable.
    } on PlatformException {
      // Same as above.
    }
  }

  /// Whether this screen gets a full-screen control at all.
  bool isAvailable(BuildContext context) =>
      isWindowBased || rotatesToLandscape(context);

  /// Phones go full screen by turning to landscape.
  bool rotatesToLandscape(BuildContext context) =>
      _isMobile &&
      !_television &&
      MediaQuery.sizeOf(context).shortestSide < 600;

  /// Whether the player currently fills the screen.
  bool isOn(BuildContext context) => isWindowBased
      ? active.value
      : MediaQuery.orientationOf(context) == Orientation.landscape;

  /// Desktop: enter or leave the full-screen window.
  Future<void> setWindow(bool enabled) async {
    if (!isWindowBased) return;
    try {
      await _channel.invokeMethod<void>('set', enabled);
      active.value = enabled;
    } on MissingPluginException {
      // Older runner.
    } on PlatformException {
      // The window refused; `active` keeps its real value.
    }
  }

  /// Phones: lock to landscape (full screen) or back to portrait.
  Future<void> setPhoneLandscape(bool landscape) =>
      SystemChrome.setPreferredOrientations(
        landscape
            ? const [
                DeviceOrientation.landscapeLeft,
                DeviceOrientation.landscapeRight,
              ]
            : const [DeviceOrientation.portraitUp],
      );
}
