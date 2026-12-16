import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// User preferences that survive restarts: theme mode and favorite channels.
class AppSettings extends ChangeNotifier {
  AppSettings._(this._prefs)
    : _themeMode = _parseMode(_prefs.getString(_themeKey)),
      _favorites = {...?_prefs.getStringList(_favoritesKey)};

  static const _themeKey = 'theme_mode';
  static const _favoritesKey = 'favorite_channels';

  static Future<AppSettings> load() async =>
      AppSettings._(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;
  ThemeMode _themeMode;
  final Set<String> _favorites; // insertion-ordered (LinkedHashSet)

  ThemeMode get themeMode => _themeMode;
  Set<String> get favorites => Set.unmodifiable(_favorites);
  bool isFavorite(String channelId) => _favorites.contains(channelId);

  void setThemeMode(ThemeMode mode) {
    if (mode == _themeMode) return;
    _themeMode = mode;
    _prefs.setString(_themeKey, mode.name);
    notifyListeners();
  }

  /// Returns the new state: true if the channel is now a favorite.
  bool toggleFavorite(String channelId) {
    final added = _favorites.add(channelId);
    if (!added) _favorites.remove(channelId);
    _prefs.setStringList(_favoritesKey, _favorites.toList());
    notifyListeners();
    return added;
  }

  static ThemeMode _parseMode(String? raw) => ThemeMode.values.firstWhere(
    (m) => m.name == raw,
    orElse: () => ThemeMode.system,
  );
}

/// Makes [AppSettings] reachable from anywhere below it and rebuilds
/// dependents when it changes.
class SettingsScope extends InheritedNotifier<AppSettings> {
  const SettingsScope({
    super.key,
    required AppSettings settings,
    required super.child,
  }) : super(notifier: settings);

  /// Non-subscribing lookup, for use in callbacks.
  static AppSettings read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SettingsScope>()!.notifier!;

  static AppSettings of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingsScope>()!.notifier!;
}
