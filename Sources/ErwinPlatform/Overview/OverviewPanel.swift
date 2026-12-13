import AppKit

/// The overview's window on one display: borderless, just below the menu bar so the menu bar
/// stays visible, above the Dock, and far below the Force Quit window (layer 996,
/// `devdocs/macos-behaviour.md`), so a stuck overview never hides the way out. It takes the keys
/// without activating erwind, which macOS doesn't let a background app do to itself. It comes and
/// goes without AppKit's animation, which would grow it in from a little smaller: the wallpaper
/// behind the overview must not move at all as it opens, only blur.
final class OverviewPanel: NSPanel {
  init(frame: CGRect) {
    super.init(
      contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
      defer: false)
    isReleasedWhenClosed = false
    isOpaque = false
    backgroundColor = .clear
    hasShadow = false
    hidesOnDeactivate = false
    animationBehavior = .none
    // macOS stops a window drawing when what is above it draws opaquely, and the overview draws its
    // background so; a hair short of opaque, the windows behind it keep drawing: a live picture's
    // stream, and the current workspace's windows a swipe scrolls behind it. At 0.999 they don't
    // show through, as behind a slide's panel (`devdocs/macos-behaviour.md`).
    alphaValue = 0.999
    level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue - 1)
    collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
  }

  override var canBecomeKey: Bool { true }
}
