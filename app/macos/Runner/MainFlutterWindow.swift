import Cocoa
import FlutterMacOS

/// Height of the macOS title bar strip that the app draws under.
/// Must match `kMacTitleBarHeight` in lib/platform/window_chrome.dart.
private let titleBarHeight: CGFloat = 28

/// Default size of the floating mini player (16:9).
private let miniPlayerSize = NSSize(width: 480, height: 270)

class MainFlutterWindow: NSWindow {
  private var dragStrip: WindowDragStrip?
  private var normalMinSize = NSSize(width: 420, height: 560)
  /// Window frame to return to when leaving the floating mini player.
  private var frameBeforeMini: NSRect?
  private var fullscreenChannel: FlutterMethodChannel?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    // Seamless title bar: the app's own background runs to the top edge and
    // the traffic lights float over it, like Finder or Music.
    title = "Telelegion"  // still shown in Mission Control and the Window menu
    titleVisibility = .hidden
    titlebarAppearsTransparent = true
    styleMask.insert(.fullSizeContentView)
    collectionBehavior = [.fullScreenPrimary]
    minSize = normalMinSize

    // The Flutter view swallows clicks in the title bar area, so a thin strip
    // on top takes over moving and double-click zooming the window.
    let dragStrip = WindowDragStrip()
    dragStrip.translatesAutoresizingMaskIntoConstraints = false
    flutterViewController.view.addSubview(dragStrip)
    NSLayoutConstraint.activate([
      dragStrip.topAnchor.constraint(equalTo: flutterViewController.view.topAnchor),
      dragStrip.leadingAnchor.constraint(equalTo: flutterViewController.view.leadingAnchor),
      dragStrip.trailingAnchor.constraint(equalTo: flutterViewController.view.trailingAnchor),
      dragStrip.heightAnchor.constraint(equalToConstant: titleBarHeight),
    ])
    self.dragStrip = dragStrip

    // Lets the app match the window appearance (title bar buttons, menus,
    // window border) to its own light/dark setting.
    let channel = FlutterMethodChannel(
      name: "telelegion/window",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "setDarkAppearance":
        let dark = (call.arguments as? Bool) ?? false
        self?.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        result(nil)
      case "enterMiniPlayer":
        self?.enterMiniPlayer()
        result(nil)
      case "exitMiniPlayer":
        self?.exitMiniPlayer()
        result(nil)
      case "windowDragStart":
        self?.dragStart()
        result(nil)
      case "windowDragUpdate":
        self?.dragUpdate()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    // Full screen from the player; the green button's changes are reported
    // back so the player's control stays in sync.
    let fullscreenChannel = FlutterMethodChannel(
      name: "telelegion/fullscreen",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    fullscreenChannel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      switch call.method {
      case "get":
        result(self.isFullScreen)
      case "set":
        let enable = (call.arguments as? Bool) ?? false
        if self.frameBeforeMini != nil { self.exitMiniPlayer() }
        if enable != self.isFullScreen { self.toggleFullScreen(nil) }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    self.fullscreenChannel = fullscreenChannel
    for (name, on) in [
      (NSWindow.didEnterFullScreenNotification, true),
      (NSWindow.didExitFullScreenNotification, false),
    ] {
      NotificationCenter.default.addObserver(forName: name, object: self, queue: .main) {
        [weak self] _ in self?.fullScreenChanged(on)
      }
    }

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }

  // MARK: Full screen

  private var isFullScreen: Bool { styleMask.contains(.fullScreen) }

  private func fullScreenChanged(_ on: Bool) {
    // The drag strip would only block clicks at the top of a full-screen
    // window, where the title bar slides in over the content instead.
    dragStrip?.isHidden = on || frameBeforeMini != nil
    fullscreenChannel?.invokeMethod("changed", arguments: on)
  }

  // MARK: Floating mini player

  private var trafficLights: [NSButton] {
    [.closeButton, .miniaturizeButton, .zoomButton].compactMap { standardWindowButton($0) }
  }

  /// Shrinks the window to a small always-on-top video window in the
  /// bottom corner of the screen, visible on every Space.
  private func enterMiniPlayer() {
    guard frameBeforeMini == nil else { return }
    if styleMask.contains(.fullScreen) {
      toggleFullScreen(nil)
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
        self?.enterMiniPlayer()
      }
      return
    }
    frameBeforeMini = frame
    level = .floating
    collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    trafficLights.forEach { $0.isHidden = true }
    dragStrip?.isHidden = true  // the Flutter side handles dragging
    minSize = NSSize(width: 256, height: 144)
    contentAspectRatio = miniPlayerSize

    let visible = (screen ?? NSScreen.main)?.visibleFrame ?? frame
    let target = NSRect(
      x: visible.maxX - miniPlayerSize.width - 20,
      y: visible.minY + 20,
      width: miniPlayerSize.width,
      height: miniPlayerSize.height)
    setFrame(target, display: true, animate: true)
  }

  private func exitMiniPlayer() {
    guard let restore = frameBeforeMini else { return }
    frameBeforeMini = nil
    level = .normal
    collectionBehavior = [.fullScreenPrimary]
    trafficLights.forEach { $0.isHidden = false }
    dragStrip?.isHidden = false
    resizeIncrements = NSSize(width: 1, height: 1)  // clears the aspect ratio
    minSize = normalMinSize
    setFrame(restore, display: true, animate: true)
  }

  // Dragging uses the global cursor position: moving the window shifts the
  // pointer's local coordinates, so Flutter's pan deltas would fight it.
  private var dragAnchor: (mouse: NSPoint, origin: NSPoint)?

  private func dragStart() {
    dragAnchor = (NSEvent.mouseLocation, frame.origin)
  }

  private func dragUpdate() {
    guard let anchor = dragAnchor else { return }
    let mouse = NSEvent.mouseLocation
    setFrameOrigin(NSPoint(
      x: anchor.origin.x + mouse.x - anchor.mouse.x,
      y: anchor.origin.y + mouse.y - anchor.mouse.y))
  }
}

/// Invisible strip that behaves like a native title bar.
private final class WindowDragStrip: NSView {
  override var mouseDownCanMoveWindow: Bool { true }

  override func mouseDown(with event: NSEvent) {
    guard event.clickCount == 2 else {
      window?.performDrag(with: event)
      return
    }
    // Honour System Settings › Desktop & Dock › "Double-click a window's title bar to".
    switch UserDefaults.standard.string(forKey: "AppleActionOnDoubleClick") {
    case "Minimize": window?.performMiniaturize(nil)
    case "None": break
    default: window?.performZoom(nil)
    }
  }
}
