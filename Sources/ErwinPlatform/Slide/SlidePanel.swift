import AppKit

/// The panel a picture slide covers a display's visible frame with: borderless, at the overview's
/// level (above the Dock, far below the Force Quit window, so a stuck panel never hides the way
/// out), and letting every click through to what is under it. It comes and goes without AppKit's
/// animation.
final class SlidePanel: NSPanel {
  /// `frame` in AppKit's coordinates.
  init(frame: CGRect) {
    super.init(
      contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
      defer: false)
    isReleasedWhenClosed = false
    isOpaque = false
    backgroundColor = .black
    hasShadow = false
    hidesOnDeactivate = false
    animationBehavior = .none
    ignoresMouseEvents = true
    // Behind an opaque panel an idle window stops drawing, and its picture, taken once it is in
    // its slot under the panel, comes out empty (`devdocs/macos-behaviour.md`, Slides as pictures).
    alphaValue = 0.999
    level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue - 1)
    collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
    let content = NSView(frame: CGRect(origin: .zero, size: frame.size))
    content.wantsLayer = true
    content.layer?.masksToBounds = true
    contentView = content
  }
}
