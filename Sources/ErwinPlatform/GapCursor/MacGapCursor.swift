import AppKit
import ErwinRuntime
import ErwinServer

/// The real `GapCursor`: an empty borderless window over the gap that shows the resize cursor. At
/// the normal level, so another app's window brought over the gap covers it. A press there still
/// reaches the event tap first, but a click lands on this window rather than the desktop.
///
/// Measured: `NSCursor.set()` from erwind in the background is undone at once, even after the
/// private `SetsCursorInBackground` call; with that call and the window under the pointer taking
/// mouse events (a tracking area setting the cursor), the resize cursor shows. Whether the
/// private call is still needed with the window was not settled.
///
/// Measured on macOS 27: a cursor set from that tracking area is undone just after each move, and
/// `cursorUpdate` never comes. Setting it again a moment after the move keeps it.
@MainActor
package final class MacGapCursor: GapCursor {
  private let window: NSWindow
  private let content = CursorView()

  package init() {
    window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: true)
    window.isReleasedWhenClosed = false
    window.isOpaque = false
    window.backgroundColor = .clear
    window.hasShadow = false
    // Set on purpose: by default, the clear parts of a window let mouse events through.
    window.ignoresMouseEvents = false
    window.level = .normal
    window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .transient]
    window.contentView = content
    Self.setsCursorInBackground()
  }

  package func show(over area: CGRect) {
    guard let frame = PrimaryScreen.appKitRect(fromAX: area) else {
      Self.log.warning("gap cursor skipped - no screen listed")
      return
    }
    window.setFrame(frame, display: false)
    window.orderFrontRegardless()
    content.cursor = Self.resizeCursor(isColumnGap: area.height >= area.width)
    content.setCursor()
  }

  package func hide() {
    window.orderOut(nil)
    content.cancelPendingCursor()
    NSCursor.arrow.set()
  }

  /// The cursor of a window's own edge, as dragging a gap resizes windows too. The older
  /// `resizeLeftRight` and `resizeUpDown`, all macOS 14 has, have a bar between the arrows.
  private static func resizeCursor(isColumnGap: Bool) -> NSCursor {
    guard #available(macOS 15, *) else {
      return isColumnGap ? .resizeLeftRight : .resizeUpDown
    }
    return .frameResize(position: isColumnGap ? .right : .bottom, directions: .all)
  }

  private static func setsCursorInBackground() {
    let connection = windowServerConnection()
    let status = setConnectionProperty(
      connection, connection, "SetsCursorInBackground" as CFString, kCFBooleanTrue)
    if status != .success {
      log.warning("cursor setting refused - in the background - error \(status.rawValue)")
    }
  }

  private static let log = ErwinLog(category: "pointer")

  /// Sets its cursor whenever the pointer enters or moves over it, even with erwind in the
  /// background.
  private final class CursorView: NSView {
    var cursor = NSCursor.arrow
    private static let setAgainDelay: TimeInterval = 0.05

    func setCursor() {
      cursor.set()
      cancelPendingCursor()
      perform(#selector(setCursorAgain), with: nil, afterDelay: Self.setAgainDelay)
    }

    func cancelPendingCursor() {
      NSObject.cancelPreviousPerformRequests(
        withTarget: self, selector: #selector(setCursorAgain), object: nil)
    }

    @objc private func setCursorAgain() { cursor.set() }

    override func updateTrackingAreas() {
      super.updateTrackingAreas()
      for area in trackingAreas { removeTrackingArea(area) }
      addTrackingArea(
        NSTrackingArea(
          rect: .zero,
          options: [
            .mouseEnteredAndExited, .mouseMoved, .cursorUpdate, .activeAlways, .inVisibleRect,
          ],
          owner: self))
    }

    override func mouseEntered(with event: NSEvent) { setCursor() }
    override func mouseMoved(with event: NSEvent) { setCursor() }
    override func mouseExited(with event: NSEvent) { cancelPendingCursor() }
    override func cursorUpdate(with event: NSEvent) { cursor.set() }
  }
}

// The window server's private calls, in CoreGraphics (SkyLight) since macOS 10.x.
@_silgen_name("CGSMainConnectionID")
private func windowServerConnection() -> Int32

@_silgen_name("CGSSetConnectionProperty")
private func setConnectionProperty(
  _ connection: Int32, _ target: Int32, _ key: CFString, _ value: CFTypeRef
) -> CGError
