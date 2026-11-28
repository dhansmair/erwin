import ApplicationServices
import Foundation
import TylerCore

@testable import TylerPlatform

/// Native tab groups: the tab shown is listed, the others are valid elements left off the list.
extension FakeAXClient {
  /// A window's `AXTabGroup`, and the tab buttons in it.
  private static let tabGroupBase: pid_t = 3_000_000
  private static let tabButton: pid_t = 4_000_000

  /// `tab`, another tab of `window`'s group, is shown in its place, which `AXWindows` now lists
  /// instead, in `window`'s frame; `window` stays a valid element, hidden.
  func showTab(_ tab: UInt32, inPlaceOf window: UInt32, tabs: Int) {
    lock.withLock {
      guard let shown = state.windows[WindowID(window)] else { return }
      if state.windows[WindowID(tab)] == nil { state.windows[WindowID(tab)] = shown }
      state.windows[WindowID(tab)]?.frame = shown.frame
      if let index = state.appWindows[shown.app]?.firstIndex(of: WindowID(window)) {
        state.appWindows[shown.app]?[index] = WindowID(tab)
      }
      state.tabCounts[WindowID(window)] = nil
      state.tabCounts[WindowID(tab)] = tabs
      if state.focused[shown.app] == WindowID(window) { state.focused[shown.app] = WindowID(tab) }
    }
  }

  /// Every app refuses to register `name`, as some apps refuse a notification they don't send.
  func refuse(_ name: String) {
    lock.withLock { _ = state.refusedNotifications.insert(name) }
  }

  /// Reading the window's attributes fails (`true`) or works again, while it keeps its number.
  func failReads(of id: UInt32, _ isFailing: Bool) {
    lock.withLock {
      if isFailing {
        state.failingReads.insert(WindowID(id))
      } else {
        state.failingReads.remove(WindowID(id))
      }
    }
  }

  /// The window shows a tab view of `count` panes (as a settings window does): an `AXTabGroup`
  /// child of the window's height, not a strip along its top.
  func showTabView(in id: UInt32, panes count: Int) {
    lock.withLock {
      state.tabCounts[WindowID(id)] = count
      state.tabViews.insert(WindowID(id))
    }
  }

  /// The window shows `count` tabs: a tab group from 2 on.
  func setTabs(_ id: UInt32, _ count: Int) {
    lock.withLock { state.tabCounts[WindowID(id)] = count }
  }

  /// `AXWindows` lists the window again, as a tab moved to a window of its own.
  func list(_ id: UInt32) {
    lock.withLock {
      guard let window = state.windows[WindowID(id)],
        state.appWindows[window.app]?.contains(WindowID(id)) == false
      else { return }
      state.appWindows[window.app]?.append(WindowID(id))
    }
  }

  /// `AXWindows` no longer lists the window, which stays valid: it joined a tab group, or is on
  /// another Space.
  func unlist(_ id: UInt32) {
    lock.withLock {
      guard let window = state.windows[WindowID(id)] else { return }
      state.appWindows[window.app]?.removeAll { $0 == WindowID(id) }
    }
  }

  /// A window's children and its tab group's attributes; `nil` for anything else. Call with the
  /// lock held.
  /// A tab group's frame: a strip 28 points high along its window's top, or the window's height
  /// for a tab view. `nil` for anything else. Call with the lock held.
  func tabGroupValues(_ attributes: [String], of key: pid_t) -> [AnyObject]? {
    guard (Self.tabGroupBase..<Self.tabButton).contains(key) else { return nil }
    let id = WindowID(UInt32(key - Self.tabGroupBase))
    let window = state.windows[id]?.frame ?? .zero
    var origin = window.origin
    var size = CGSize(
      width: window.width, height: state.tabViews.contains(id) ? window.height : 28)
    return attributes.map { attribute -> AnyObject in
      switch attribute {
      case kAXPositionAttribute: AXValueCreate(.cgPoint, &origin) ?? Self.missing
      case kAXSizeAttribute: AXValueCreate(.cgSize, &size) ?? Self.missing
      default: Self.missing
      }
    }
  }

  func tabGroupValue(_ attribute: String, of key: pid_t) -> CFTypeRef? {
    if attribute == kAXChildrenAttribute, let id = Self.windowID(of: key) {
      let hasGroup = (state.tabCounts[id] ?? 1) > 1
      return
        (hasGroup ? [AXUIElementCreateApplication(Self.tabGroupBase + key - Self.windowBase)] : [])
        as CFArray
    }
    guard (Self.tabGroupBase..<Self.tabButton).contains(key) else { return nil }
    let id = WindowID(UInt32(key - Self.tabGroupBase))
    switch attribute {
    case kAXRoleAttribute: return kAXTabGroupRole as CFString
    case kAXTabsAttribute:
      let count = state.tabCounts[id] ?? 1
      return (0..<count).map { _ in AXUIElementCreateApplication(Self.tabButton) } as CFArray
    default: return nil
    }
  }
}
