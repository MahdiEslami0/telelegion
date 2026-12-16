# Graph Report - app  (2026-12-16)

## Corpus Check
- 45 files · ~24,718 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 50 file(s) not represented in the graph (top: (none) 8, .xcconfig 8, .plist 7)
- WARNING: 50 of 99 files seen (51%) have no supported extractor and are missing from this graph entirely. It may look complete while representing only part of the codebase.

## Summary
- 639 nodes · 811 edges · 32 communities (23 shown, 9 thin omitted)
- Extraction: 97% EXTRACTED · 3% INFERRED · 0% AMBIGUOUS · INFERRED: 23 edges (avg confidence: 0.83)
- Token cost: 64,781 input · 0 output

## Community Hubs (Navigation)
- Player Screen & Playback
- Home Screen Logic
- macOS Runner & Window
- iOS Runner
- Channel Loading & Source Ranking
- Package Dependencies
- Channel Data Model
- Win32Window
- App Entry & Theme Switch
- Settings & Favorites
- Channel Cards & Logos
- Material 3 Theme
- floating_player.dart
- Category Metadata
- Home & Player Widgets
- Android PiP Activity
- Product Features (README)
- App Icon Design
- Lint Config
- update_and_channels_test.dart
- Channel Navigation
- FlutterWindow
- update_service.dart
- utils.cpp
- update_prompt.dart
- channel_repository.dart
- static const

## God Nodes (most connected - your core abstractions)
1. `Win32Window` - 27 edges
2. `dependencies` - 13 edges
3. `FlutterWindow` - 12 edges
4. `MainFlutterWindow` - 12 edges
5. `MainActivity` - 10 edges
6. `WindowClassRegistrar` - 8 edges
7. `WindowDragStrip` - 7 edges
8. `FlutterWindow::OnCreate()` - 6 edges
9. `Telelegion (Flutter live satellite TV app)` - 6 edges
10. `wWinMain()` - 5 edges

## Surprising Connections (you probably didn't know these)
- `FlutterWindow::OnCreate()` --calls--> `RegisterPlugins()`  [INFERRED]
  app/windows/runner/flutter_window.cpp → app/windows/flutter/generated_plugin_registrant.cc
- `wWinMain()` --calls--> `CreateAndAttachConsole()`  [INFERRED]
  app/windows/runner/main.cpp → app/windows/runner/utils.cpp
- `FlutterWindow` --inherits--> `Win32Window`  [EXTRACTED]
  app/windows/runner/flutter_window.h → app/windows/runner/win32_window.h
- `wWinMain()` --calls--> `GetCommandLineArguments()`  [INFERRED]
  app/windows/runner/main.cpp → app/windows/runner/utils.cpp
- `FlutterWindow::OnCreate()` --calls--> `Win32Window::OnCreate()`  [EXTRACTED]
  app/windows/runner/flutter_window.cpp → app/windows/runner/win32_window.cpp

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Broadcast TV / streaming visual motif (TV + play + signal + live tip)** — assets_branding_logo_macos_retro_tv_mascot, assets_branding_logo_macos_play_button, assets_branding_logo_macos_signal_waves, assets_branding_logo_macos_glowing_antenna_tip [INFERRED 0.85]
- **Source selection pipeline: parallel testing, ranking cache, failover** — app_readme_automatic_best_source_selection, app_readme_parallel_hls_source_testing, app_readme_ranking_result_cache, app_readme_automatic_source_failover [INFERRED 0.85]

## Communities (32 total, 9 thin omitted)

### Community 0 - "Player Screen & Playback"
Cohesion: 0.03
Nodes (59): _active, activeIndex, _boot, _buffering, _bufferingSub, build, _bumpChrome, channel (+51 more)

### Community 1 - "Home Screen Logic"
Cohesion: 0.04
Nodes (35): all, body, build, _Categories, _category, _categoryOrder, channels, count (+27 more)

### Community 2 - "macOS Runner & Window"
Cohesion: 0.06
Nodes (21): Cocoa, Flutter, FlutterMacOS, Foundation, SceneDelegate, RunnerTests, RegisterGeneratedPlugins(), MainFlutterWindow (+13 more)

### Community 4 - "Channel Loading & Source Ranking"
Cohesion: 0.14
Nodes (12): _cachePrefix, _cacheTtl, _client, invalidate, _maxBandwidthKbps, orderedSources, _probe, quickOrder (+4 more)

### Community 5 - "Package Dependencies"
Cohesion: 0.07
Nodes (27): dependencies, cached_network_image, cupertino_icons, flutter, google_fonts, http, media_kit, media_kit_libs_video (+19 more)

### Community 6 - "Channel Data Model"
Cohesion: 0.09
Nodes (20): bandwidthKbps, category, displayName, error, fromJson, id, isIran, label (+12 more)

### Community 7 - "Win32Window"
Cohesion: 0.06
Nodes (23): FlutterWindow::OnCreate(), Win32Window::Destroy(), Win32Window::GetClientArea(), Win32Window::GetHandle(), Win32Window::OnCreate(), Win32Window::Show(), EnableFullDpiSupportIfAvailable(), EnableNonClientDpiScaling (+15 more)

### Community 8 - "App Entry & Theme Switch"
Cohesion: 0.17
Nodes (8): build, channelId, FavoriteButton, _modes, size, ThemeModeMenuButton, ThemeModeSegmented, tonal

### Community 9 - "Settings & Favorites"
Cohesion: 0.10
Nodes (14): AppSettings, _favorites, _favoritesKey, isFavorite, load, of, _parseMode, _prefs (+6 more)

### Community 10 - "Channel Cards & Logos"
Cohesion: 0.07
Nodes (21): Channel, WindowChrome, _WindowChromeState, HomeScreen, _HomeScreenState, PlayerScreen, _PlayerScreenState, build (+13 more)

### Community 11 - "Material 3 Theme"
Cohesion: 0.11
Nodes (13): base, brandGradient, brandSeed, buildAppTheme, _buildTheme, copyWith, fontFamily, liveRed (+5 more)

### Community 12 - "floating_player.dart"
Cohesion: 0.05
Nodes (28): build, main, repository, settings, TelelegionApp, active, _channel, dragStart (+20 more)

### Community 13 - "Category Metadata"
Cohesion: 0.12
Nodes (14): allCategory, _byName, CategoryMeta, fa, faDigits, _fallback, favoritesCategory, icon (+6 more)

### Community 14 - "Home & Player Widgets"
Cohesion: 0.12
Nodes (16): _Brand, _CategoryChips, _CategoryDrawer, _ChannelPane, _DrawerItem, _EmptyState, _HeroBanner, _BottomBar (+8 more)

### Community 16 - "Product Features (README)"
Cohesion: 0.24
Nodes (6): Telelegion README, Android Manifest Internet + Cleartext HTTP Permission, Channel List (332 channels), Flutter, Persian RTL UI with Search and Category Filter, Telelegion (Flutter live satellite TV app)

### Community 17 - "App Icon Design"
Cohesion: 0.43
Nodes (7): Telelegion macOS App Icon (logo_macos.svg), Brand Gradient Palette (indigo #1E1466 -> violet #6D28D9 -> fuchsia #C026D3 -> rose #FB7185), Glowing Red Antenna Tip (live indicator), Play Triangle (purple-to-pink gradient), Retro TV Body with Antennas, Broadcast Signal Waves, macOS Squircle Tile (rx=185 clipPath + drop shadow)

### Community 18 - "Lint Config"
Cohesion: 0.33
Nodes (5): analyzer, exclude, include, linter, rules

### Community 25 - "FlutterWindow"
Cohesion: 0.07
Nodes (7): RegisterPlugins(), FlutterWindow::OnDestroy(), FlutterWindow, flutter_controller_, FlutterWindow::FlutterWindow(), project_, Win32Window::OnDestroy()

### Community 26 - "update_service.dart"
Cohesion: 0.07
Nodes (22): AppRelease, assetFor, assets, _channel, check, _client, compareVersions, currentVersion (+14 more)

### Community 27 - "utils.cpp"
Cohesion: 0.12
Nodes (4): wWinMain(), CreateAndAttachConsole(), GetCommandLineArguments(), Utf8FromUtf16()

### Community 28 - "update_prompt.dart"
Cohesion: 0.12
Nodes (14): asset, build, canInstall, checkForUpdates, _checking, choice, manual, messenger (+6 more)

### Community 29 - "channel_repository.dart"
Cohesion: 0.15
Nodes (7): _cache, _cacheKey, _client, loadChannels, _loadedBody, parse, refreshFromRemote

### Community 30 - "static const"
Cohesion: 0.22
Nodes (7): AppConfig, channelListUrls, _channelsPath, githubOwner, githubRepo, latestReleaseApi, releasesPage

## Knowledge Gaps
- **281 isolated node(s):** `AppConfig`, `githubOwner`, `githubRepo`, `_channelsPath`, `channelListUrls` (+276 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 427 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **9 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `Win32Window` connect `Win32Window` to `FlutterWindow`, `utils.cpp`?**
  _High betweenness centrality (0.079) - this node is a cross-community bridge._
- **What connects `AppConfig`, `githubOwner`, `githubRepo` to the rest of the system?**
  _281 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Player Screen & Playback` be split into smaller, more focused modules?**
  _Cohesion score 0.028169014084507043 - nodes in this community are weakly interconnected._
- **Why does `FlutterWindow` connect `FlutterWindow` to `utils.cpp`, `Win32Window`?**
  _High betweenness centrality (0.025) - this node is a cross-community bridge._
- **Should `Home Screen Logic` be split into smaller, more focused modules?**
  _Cohesion score 0.044444444444444446 - nodes in this community are weakly interconnected._
- **Why does `ChannelRepository` connect `floating_player.dart` to `Home Screen Logic`, `channel_repository.dart`?**
  _High betweenness centrality (0.014) - this node is a cross-community bridge._
- **Should `macOS Runner & Window` be split into smaller, more focused modules?**
  _Cohesion score 0.05507246376811594 - nodes in this community are weakly interconnected._