import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';

import 'platform/fullscreen.dart';
import 'platform/window_chrome.dart';
import 'screens/home_screen.dart';
import 'services/app_settings.dart';
import 'services/channel_repository.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  // Draw behind transparent status/navigation bars on Android and iOS.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final settings = await AppSettings.load();
  await AppFullscreen.instance.init();
  runApp(TelelegionApp(settings: settings, repository: ChannelRepository()));
}

class TelelegionApp extends StatelessWidget {
  const TelelegionApp({
    super.key,
    required this.settings,
    required this.repository,
  });

  final AppSettings settings;
  final ChannelRepository repository;

  @override
  Widget build(BuildContext context) {
    return SettingsScope(
      settings: settings,
      child: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => MaterialApp(
          title: 'Telelegion',
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(Brightness.light),
          darkTheme: buildAppTheme(Brightness.dark),
          themeMode: settings.themeMode,
          themeAnimationDuration: const Duration(milliseconds: 300),
          locale: const Locale('fa'),
          builder: (context, child) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: WindowChrome(child: child ?? const SizedBox.shrink()),
            );
          },
          home: HomeScreen(repository: repository),
        ),
      ),
    );
  }
}
