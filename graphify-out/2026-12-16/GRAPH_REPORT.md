# Graph Report - app  (2026-12-16)

## Corpus Check
- Corpus is ~19,725 words - fits in a single context window. You may not need a graph.

## Summary
- 449 nodes · 547 edges · 25 communities (18 shown, 7 thin omitted)
- Extraction: 98% EXTRACTED · 2% INFERRED · 0% AMBIGUOUS · INFERRED: 9 edges (avg confidence: 0.81)
- Token cost: 64,781 input · 0 output

## Community Hubs (Navigation)
- Player Screen & Playback
- Home Screen Logic
- macOS Runner & Window
- iOS Runner
- Channel Loading & Source Ranking
- Package Dependencies
- Channel Data Model
- Window Chrome
- App Entry & Theme Switch
- Settings & Favorites
- Channel Cards & Logos
- Material 3 Theme
- Floating Player
- Category Metadata
- Home & Player Widgets
- Android PiP Activity
- Product Features (README)
- App Icon Design
- Lint Config
- Unit Tests
- Channel Navigation

## God Nodes (most connected - your core abstractions)
1. `MainFlutterWindow` - 12 edges
2. `dependencies` - 10 edges
3. `MainActivity` - 9 edges
4. `WindowDragStrip` - 7 edges
5. `Telelegion (Flutter live satellite TV app)` - 6 edges
6. `AppDelegate` - 5 edges
7. `Telelegion macOS App Icon (logo_macos.svg)` - 5 edges
8. `Channel` - 4 edges
9. `AppSettings` - 4 edges
10. `FlutterMacOS` - 4 edges

## Surprising Connections (you probably didn't know these)
- `TelelegionApp` --inherits--> `StatelessWidget`  [EXTRACTED]
  lib/main.dart →   _Bridges community 8 → community 14_
- `ChannelLogo` --inherits--> `StatelessWidget`  [EXTRACTED]
  lib/widgets/channel_logo.dart →   _Bridges community 14 → community 10_

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Source selection pipeline: parallel testing, ranking cache, failover** — readme_automatic_best_source_selection, readme_parallel_hls_source_testing, readme_ranking_result_cache, readme_automatic_source_failover [INFERRED 0.85]
- **Broadcast TV / streaming visual motif (TV + play + signal + live tip)** — assets_branding_logo_macos_retro_tv_mascot, assets_branding_logo_macos_play_button, assets_branding_logo_macos_signal_waves, assets_branding_logo_macos_glowing_antenna_tip [INFERRED 0.85]

## Communities (25 total, 7 thin omitted)

### Community 0 - "Player Screen & Playback"
Cohesion: 0.03
Nodes (58): _active, activeIndex, _boot, _buffering, _bufferingSub, build, _bumpChrome, channel (+50 more)

### Community 1 - "Home Screen Logic"
Cohesion: 0.05
Nodes (34): all, body, build, _Categories, _category, _categoryOrder, channels, count (+26 more)

### Community 2 - "macOS Runner & Window"
Cohesion: 0.08
Nodes (15): Cocoa, FlutterMacOS, Foundation, RegisterGeneratedPlugins(), MainFlutterWindow, .trafficLights, WindowDragStrip, .mouseDownCanMoveWindow (+7 more)

### Community 3 - "iOS Runner"
Cohesion: 0.09
Nodes (7): Flutter, AppDelegate, SceneDelegate, RunnerTests, AppDelegate, RunnerTests, UIKit

### Community 4 - "Channel Loading & Source Ranking"
Cohesion: 0.08
Nodes (16): _cache, categories, ChannelRepository, loadChannels, _cachePrefix, _cacheTtl, _client, invalidate (+8 more)

### Community 5 - "Package Dependencies"
Cohesion: 0.08
Nodes (24): dependencies, cached_network_image, cupertino_icons, flutter, google_fonts, http, media_kit, media_kit_libs_video (+16 more)

### Community 6 - "Channel Data Model"
Cohesion: 0.08
Nodes (20): bandwidthKbps, category, displayName, error, fromJson, id, isIran, label (+12 more)

### Community 7 - "Window Chrome"
Cohesion: 0.10
Nodes (15): build, _channel, child, createState, _isMacOS, _isMobile, kMacTitleBarHeight, _sentBrightness (+7 more)

### Community 8 - "App Entry & Theme Switch"
Cohesion: 0.09
Nodes (12): build, main, settings, TelelegionApp, build, channelId, FavoriteButton, _modes (+4 more)

### Community 9 - "Settings & Favorites"
Cohesion: 0.11
Nodes (14): AppSettings, _favorites, _favoritesKey, isFavorite, load, of, _parseMode, _prefs (+6 more)

### Community 10 - "Channel Cards & Logos"
Cohesion: 0.11
Nodes (12): Channel, build, channel, ChannelLogo, radius, size, build, channel (+4 more)

### Community 11 - "Material 3 Theme"
Cohesion: 0.11
Nodes (13): base, brandGradient, brandSeed, buildAppTheme, _buildTheme, copyWith, fontFamily, liveRed (+5 more)

### Community 12 - "Floating Player"
Cohesion: 0.11
Nodes (13): active, _channel, dragStart, dragUpdate, enter, exit, FloatingPlayer, instance (+5 more)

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

## Knowledge Gaps
- **214 isolated node(s):** `settings`, `main`, `build`, `allCategory`, `favoritesCategory` (+209 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 304 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **7 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `Channel` connect `Channel Cards & Logos` to `Player Screen & Playback`, `Channel Data Model`?**
  _High betweenness centrality (0.016) - this node is a cross-community bridge._
- **What connects `settings`, `main`, `build` to the rest of the system?**
  _214 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Player Screen & Playback` be split into smaller, more focused modules?**
  _Cohesion score 0.029411764705882353 - nodes in this community are weakly interconnected._
- **Why does `StreamSource` connect `Channel Data Model` to `Player Screen & Playback`?**
  _High betweenness centrality (0.006) - this node is a cross-community bridge._
- **Should `Home Screen Logic` be split into smaller, more focused modules?**
  _Cohesion score 0.047619047619047616 - nodes in this community are weakly interconnected._
- **Should `macOS Runner & Window` be split into smaller, more focused modules?**
  _Cohesion score 0.07765151515151515 - nodes in this community are weakly interconnected._
- **Should `iOS Runner` be split into smaller, more focused modules?**
  _Cohesion score 0.08923076923076922 - nodes in this community are weakly interconnected._