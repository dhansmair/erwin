import CoreGraphics
import Testing
import TylerCore

@testable import TylerServer

extension Scenario {
  /// `tab`, another tab of `window`'s tab group, is shown in its place, where it was: a tab
  /// selected, one opened with Cmd-T, or the next one after the shown tab closed.
  func showTab(_ tab: UInt32, inPlaceOf window: UInt32, grownBy growth: CGFloat = 0) async {
    let windowSystem = harness.windowSystem
    guard let index = windowSystem.windows.firstIndex(where: { $0.id.rawValue == window }) else {
      Issue.record("no window \(window) to show a tab in place of")
      return
    }
    var shown = windowSystem.windows[index]
    shown.id = WindowID(tab)
    shown.frame = CGRect(
      x: shown.frame.minX, y: shown.frame.minY - growth, width: shown.frame.width,
      height: shown.frame.height + growth)
    windowSystem.windows[index] = shown
    windowSystem.send(.replaced(WindowID(window), with: shown))
    await runUntilQuiet()
  }

  /// `window` joins another window's tab group as a hidden tab (Merge All Windows).
  func mergeIntoTabGroup(_ window: UInt32) async {
    harness.windowSystem.windows.removeAll { $0.id.rawValue == window }
    harness.windowSystem.send(.tabbed(WindowID(window)))
    await runUntilQuiet()
  }
}
