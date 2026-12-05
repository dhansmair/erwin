import AppKit

/// The overview's window on one display: borderless, just below the menu bar so the menu bar
/// stays visible, above the Dock, and far below the Force Quit window (layer 996,
/// `devdocs/macos-behaviour.md`), so a stuck overview never hides the way out. It takes the keys
/// without activating erwind, which macOS doesn't let a background app do to itself.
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
    acceptsMouseMovedEvents = true
    level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue - 1)
    collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
  }

  override var canBecomeKey: Bool { true }
}
