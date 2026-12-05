import CoreGraphics
import ErwinCore

/// How the window server stacks the windows on screen, for finding the window under a point. The
/// real implementation reads the window list (`ErwinPlatform.MacWindowStacking`); tests use a fake.
@MainActor
package protocol WindowStacking: AnyObject {
  /// The frontmost on-screen window containing `point` (in Accessibility coordinates), of any
  /// app and at any layer, or `nil` over nothing at all.
  func topmostWindow(at point: CGPoint) -> StackedWindow?
  /// Whether a window above the normal layer covers `point`'s whole display, as Notification
  /// Centre can. `topmostWindow(at:)` leaves those out, so it can't tell. The Dock doesn't count:
  /// its window always covers its display.
  func isOverlaid(at point: CGPoint) -> Bool
  /// Whether a menu is open: an app's menu, a context menu or a pop-up.
  var isMenuOpen: Bool { get }
  /// The on-screen windows of regular apps at the normal layer, erwind's own left out: what
  /// erwind should be able to see through Accessibility.
  var appWindowsOnScreen: Set<WindowID> { get }
  /// The same windows, front to back.
  var appWindowsFrontToBack: [WindowID] { get }
  /// Whether the window server still has `windowID`. It knows of a quit before Accessibility does
  /// (`macos-behaviour.md`, "An app's focus across displays"), and says no for a window of a hidden
  /// app, before erwind hears of the hide ("Hiding an app").
  func containsWindow(_ windowID: WindowID) -> Bool
}
