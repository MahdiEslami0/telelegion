<p align="center">
  <img src="app/assets/branding/logo_macos.png" width="160" alt="Telelegion icon">
</p>

<h1 align="center">Telelegion</h1>

<p align="center">
  Live satellite TV and radio for Persian-speaking audiences — 411 channels,<br>
  with the fastest stream source for every channel picked automatically.
</p>

---

## What it does

Most channels are published on several HLS mirrors that differ wildly in speed
and reliability, depending on where the viewer is. Telelegion hides that:

- **Instant start** — playback begins immediately on an Iran-first source order,
  with no waiting on network tests.
- **Background ranking** — all of a channel's sources are probed in parallel
  (latency, bitrate, region) and the player switches to a clearly faster one.
  Results are cached for 6 hours.
- **Automatic failover** — on a playback error or a prolonged buffer stall the
  player moves to the next source on its own.
- **Floating playback** — an always-on-top mini player on macOS, system
  picture-in-picture on Android.
- **Full screen** — native full screen on macOS, a borderless full-screen
  window on Windows, and landscape on phones.
- **Favorites, search and 21 categories** (TV and radio), with a right-to-left
  Persian interface.
- **Material 3 design** with light, dark and system themes, generated from the
  brand color of the app icon.
- **Live channel list**: new channels published to this repository reach
  every installed app on its next launch, with no app update needed.
- **In-app updates**: when a new release is published, the app offers it and
  installs it directly on Android, Android TV, Windows and macOS.
- **Android TV**: the same APK runs on TV, with remote-control navigation and a
  launcher banner.

## Download

Get the latest build from **[Releases](https://github.com/MahdiEslami0/telelegion/releases/latest)**.

| Platform | File | Notes |
|---|---|---|
| Android phone / tablet | `…-android-arm64-v8a.apk` | Most devices. Use `armeabi-v7a` for older 32-bit devices, or `universal` if you're not sure. |
| Android TV / TV box | `…-android-armeabi-v7a.apk` or `…-universal.apk` | Many TV boxes are 32-bit. The universal APK works everywhere. |
| Windows 10/11 | `…-windows-x64-setup.exe` | A per-user install with no admin prompt. A portable `.zip` is also attached. |
| macOS 12+ | `…-macos.dmg` | Drag the app into Applications. The app isn't notarized, so the first time, right-click it and choose **Open**. If macOS says it is damaged, run `xattr -dr com.apple.quarantine /Applications/Telelegion.app`. |
| iPhone / iPad | `…-ios-unsigned.ipa` | Unsigned. Install it with AltStore, Sideloadly or a similar tool. |

`SHA256SUMS.txt` lists checksums for every file.

## Repository layout

```
.
├── app/              Flutter project (the whole application)
│   ├── lib/          Dart source — see "Architecture" below
│   ├── assets/       channels.json and branding (icon SVG/PNG)
│   ├── android/  ios/  macos/   platform runners
│   └── test/
├── graphify-out/     knowledge graph of the code base (open graph.html)
└── README.md
```

## Architecture

This map comes from a [graphify](https://github.com/safishamsi/graphify) knowledge graph of the
code (639 nodes, 811 edges, 32 communities). The full graph is
[`graphify-out/graph.html`](graphify-out/graph.html), and the audit report is
[`graphify-out/GRAPH_REPORT.md`](graphify-out/GRAPH_REPORT.md).

| Area | Files | Role |
|---|---|---|
| **Channel data model** | `lib/models/channel.dart` | `Channel`, `StreamSource` and `SourceProbeResult`, whose `score` ranks a source by latency, bitrate and an Iran-region bonus. |
| **Channel loading & source ranking** | `lib/services/channel_repository.dart`, `lib/services/source_ranker.dart` | Shows the last downloaded channel list (or the bundled one) instantly, then refreshes it from GitHub. `SourceRanker` probes HLS playlists in parallel and caches rankings for 6 hours, dropping a cached ranking when a channel's sources change. |
| **Updates** | `lib/services/update_service.dart`, `lib/widgets/update_prompt.dart` | Checks the latest GitHub release, picks the right file for the platform (and the CPU type on Android), downloads it with progress, and hands it to the system installer. |
| **Remote config** | `lib/config/app_config.dart` | The repository coordinates, the channel-list mirrors and the releases API. |
| **Player screen & playback** | `lib/screens/player_screen.dart` | media_kit (mpv) player: instant start, background re-ranking, failover, stall detection, the sources sheet and keyboard shortcuts. This is the largest and least cohesive module (cohesion 0.03), so it is the first candidate to split. |
| **Home screen** | `lib/screens/home_screen.dart` | An adaptive layout using the Material 3 window size classes: a navigation drawer on wide windows, filter chips on narrow ones, a search bar, a hero banner and the channel grid. |
| **Settings & favorites** | `lib/services/app_settings.dart` | `AppSettings` (a `ChangeNotifier`) persists the theme mode and favorite channels. `SettingsScope` exposes it to the widget tree. |
| **Theme** | `lib/theme/app_theme.dart` | Material 3 `ColorScheme.fromSeed` (vibrant variant, violet seed), the brand gradient and window size classes. |
| **Category metadata** | `lib/models/category_meta.dart` | Icons per category, the favorites pseudo-category, and Persian digit and region helpers. |
| **Window chrome** | `lib/platform/window_chrome.dart` | Seamless macOS title bar inset and window appearance sync, plus a transparent status bar on mobile. |
| **Floating player** | `lib/platform/floating_player.dart` | A cross-platform front for the mini player on macOS and picture-in-picture on Android. |
| **Native runners** | `macos/Runner/MainFlutterWindow.swift`, `android/.../MainActivity.kt`, `windows/runner/` | The transparent title bar, drag strip and mini-player window on macOS. On Android: PiP, the APK installer handoff (FileProvider) and CPU-type detection. All of them talk to Dart over the `telelegion/window` method channel. |

Apart from the Win32 runner boilerplate, the most connected nodes are `MainFlutterWindow`, `MainActivity` and `AppSettings`, and the
`Channel` model is the main bridge between the data layer and the UI. The graph found no
import cycles.

### Playback flow

```
tap channel ─▶ PlayerScreen
                 ├─ SourceRanker.quickOrder()   Iran-first order, play at once
                 ├─ SourceRanker.rank()          parallel probes ─▶ cache (6 h)
                 │     └─ clearly faster source? ─▶ switch
                 └─ error / stall ─▶ failover to next source
```

## Platforms

| Platform | Status |
|---|---|
| macOS 12+ | Supported, including the seamless title bar, floating mini player and in-app updates. |
| Android | Supported, including picture-in-picture and in-app updates. |
| Android TV | Supported (same APK): remote-control navigation, a TV launcher banner and in-app updates. |
| Windows 10/11 | Supported. Built by GitHub Actions, with in-app updates through the installer. |
| iOS / iPadOS | Builds (unsigned). Floating playback isn't available, because system PiP requires AVPlayer and playback runs on mpv. iOS can't install updates itself, so the app opens the release page instead. |

## Adding or changing channels

The channel list is [`app/assets/channels.json`](app/assets/channels.json). It is
bundled into every build, and each app also downloads it from this repository at
launch:

1. Edit `app/assets/channels.json` on GitHub (or locally) and commit to `main`.
2. Running apps pick it up on their next launch, through
   `raw.githubusercontent.com` with a jsDelivr mirror as fallback for networks
   where GitHub is blocked. The jsDelivr mirror can lag by up to 12 hours.

Each channel looks like this:

```json
{
  "id": "unique_id",
  "nameFa": "نام فارسی",
  "nameEn": "English Name",
  "category": "اخبار",
  "logo": "https://…/logo.png",
  "sources": [
    { "url": "https://…/index.m3u8", "label": "سرور ایران", "region": "iran" },
    { "url": "https://…/index.m3u8", "label": "سرور خارج", "region": "worldwide" }
  ]
}
```

`region` is `iran`, `worldwide` or `unknown`. Iran sources are tried first.
Invalid JSON is ignored by the app, which keeps its previous list, but please
validate the file before pushing.

## Releasing a new version

1. Bump `version:` in `app/pubspec.yaml` (for example `1.1.0+2`; the build number
   must go up for Android to accept the update).
2. Commit, then push a `v1.1.0` tag. The tag starts
   `.github/workflows/windows-release.yml`, which builds the Windows installer and
   portable zip.
3. Run `tool/release.sh notes.md` on a Mac. It builds the Android, iOS and macOS
   files and uploads them to a **draft** release for the tag, retrying until every
   file is there.
4. The workflow attaches the Windows files and publishes the draft only once every
   platform's file is on it (if something is still missing after about 15 minutes
   it leaves the draft unpublished and fails). Installed apps only see the release
   from that point, so every platform finds its file and offers to update.

Android release builds are signed with the upload key referenced by
`app/android/key.properties` (not in git). **Every future release must use the same
key**, or Android will refuse to install updates over the existing app.

## Building

Requires Flutter 3.47+ (Dart 3.13).

```bash
cd app
flutter pub get
flutter run                      # current device
flutter build macos --release
flutter build apk --release --split-per-abi -P force-version-code-ignoring-abi=true
flutter build apk --release     # universal APK
flutter build ios --release --no-codesign
```

Keyboard shortcuts in the player: `Space` play/pause, `N` next source,
`S` sources, `F` full screen, `L` favorite, `P` floating mode, `Esc` leave full
screen, then back. Double-clicking the video toggles full screen on desktop.

## Refreshing the code graph

```bash
GRAPHIFY_OUT="$PWD/graphify-out" graphify update app   # incremental, no LLM for code
```
