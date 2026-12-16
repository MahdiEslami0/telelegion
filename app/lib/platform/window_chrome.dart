import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'fullscreen.dart';

/// Must match `titleBarHeight` in macos/Runner/MainFlutterWindow.swift.
const double kMacTitleBarHeight = 28;

bool get _isMacOS => !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;
bool get _isMobile =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

/// Fits the app to the window frame of each platform:
///
/// * macOS — the native title bar is transparent (see MainFlutterWindow), so
///   the title bar height is added to the top safe-area inset, keeping content
///   clear of the traffic lights while backgrounds run to the top edge. The
///   window appearance follows the app's own light/dark setting. In full
///   screen the inset is dropped.
/// * Android / iOS — status and navigation bars are transparent with icons
///   that contrast with the current theme.
class WindowChrome extends StatefulWidget {
  const WindowChrome({super.key, required this.child});

  final Widget child;

  @override
  State<WindowChrome> createState() => _WindowChromeState();
}

class _WindowChromeState extends State<WindowChrome> {
  static const _channel = MethodChannel('telelegion/window');
  Brightness? _sentBrightness;

  void _syncMacAppearance(Brightness brightness) {
    if (!_isMacOS || brightness == _sentBrightness) return;
    _sentBrightness = brightness;
    _channel
        .invokeMethod<void>('setDarkAppearance', brightness == Brightness.dark)
        .catchError((Object _) {}); // older runner without the channel
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;

    if (_isMacOS) {
      _syncMacAppearance(brightness);
      // In full screen the title bar slides in over the content on demand,
      // so nothing needs to stay clear of it.
      return ValueListenableBuilder<bool>(
        valueListenable: AppFullscreen.instance.active,
        builder: (context, fullscreen, child) {
          if (fullscreen) return child!;
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(
              padding: mq.padding.copyWith(
                top: mq.padding.top + kMacTitleBarHeight,
              ),
              viewPadding: mq.viewPadding.copyWith(
                top: mq.viewPadding.top + kMacTitleBarHeight,
              ),
            ),
            child: child!,
          );
        },
        child: widget.child,
      );
    }

    if (_isMobile) {
      final iconBrightness = brightness == Brightness.dark
          ? Brightness.light
          : Brightness.dark;
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: iconBrightness, // Android
          statusBarBrightness: brightness, // iOS
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: iconBrightness,
          systemNavigationBarContrastEnforced: false,
        ),
        child: widget.child,
      );
    }

    return widget.child;
  }
}
