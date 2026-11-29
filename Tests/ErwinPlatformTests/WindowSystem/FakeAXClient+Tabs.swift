import ApplicationServices
import ErwinCore
import Foundation

@testable import ErwinPlatform

/// Native tab groups: the tab shown is listed, the others are valid elements left off the list.
extension FakeAXClient {
  /// A window's `AXTabGroup`, and the tab buttons in it: a window's buttons are
  /// `tabButtonBase + 100 * window + index`.
  private static let tabGroupBase: pid_t = 3_000_000
  private static let tabButtonBase: pid_t = 4_000_000
  private static let tabButtonEnd: pid_t = 5_000_000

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

  /// The app's windows are those `frames` names, in those frames; `AXWindows` lists `listed`, in
  /// that order; each shows the tabs `tabs` gives, 1 if not named. Windows of the app not named
  /// close. A state recorded from a real app (`MacWindowSystemTests+TabTraces.swift`).
  func setWindows(
    of app: pid_t, listed: [UInt32], frames: [UInt32: CGRect], tabs: [UInt32: Int]
  ) {
    lock.withLock {
      for (id, window) in state.windows where window.app == app && frames[id.rawValue] == nil {
        state.windows[id] = nil
        if state.focused[app] == id { state.focused[app] = nil }
      }
      for (id, frame) in frames {
        let opened = Window(
          app: app, frame: frame, subrole: "AXStandardWindow", buttons: .all, isResizable: true)
        state.windows[WindowID(id), default: opened].frame = frame
        state.tabCounts[WindowID(id)] = tabs[id] ?? 1
      }
      state.appWindows[app] = listed.map(WindowID.init)
    }
  }

  /// Reading the app's `AXWindows` fails (`true`) or works again; its windows still answer.
  func failWindowList(of app: pid_t, _ isFailing: Bool) {
    lock.withLock {
      if isFailing {
        state.failingWindowLists.insert(app)
      } else {
        state.failingWindowLists.remove(app)
      }
    }
  }

  /// What the app answers for `AXWindows`: nothing if its list fails, none while windows are
  /// hidden. Call with the lock held.
  func windowList(_ windows: [WindowID], of app: pid_t) -> CFTypeRef? {
    if state.failingWindowLists.contains(app) { return nil }
    return state.isHidingWindows ? [] as CFArray : windows.map(Self.element(of:)) as CFArray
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

  /// The window's tab bar was rebuilt: the buttons read before are invalid.
  func makeTabButtonsStale(of id: UInt32) {
    lock.withLock { _ = state.staleTabButtons.insert(WindowID(id)) }
  }

  /// The group shown in the window has its tab at `index` selected.
  func selectTab(_ index: Int, of id: UInt32) {
    lock.withLock { state.selectedTabs[WindowID(id)] = index }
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
    guard (Self.tabGroupBase..<Self.tabButtonBase).contains(key) else { return nil }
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
    if let (id, index) = Self.tabButton(key) {
      guard attribute == kAXValueAttribute else { return nil }
      return (state.selectedTabs[id] ?? 0 == index ? 1 : 0) as CFNumber
    }
    guard (Self.tabGroupBase..<Self.tabButtonBase).contains(key) else { return nil }
    let id = WindowID(UInt32(key - Self.tabGroupBase))
    switch attribute {
    case kAXRoleAttribute: return kAXTabGroupRole as CFString
    case kAXTabsAttribute:
      let first = Self.tabButtonBase + 100 * pid_t(id.rawValue)
      return (0..<(state.tabCounts[id] ?? 1)).map {
        AXUIElementCreateApplication(first + pid_t($0))
      } as CFArray
    default: return nil
    }
  }

  /// Records a press of a tab button; `nil` for anything else. Call with the lock held.
  func pressTab(_ key: pid_t, _ action: String) -> AXError? {
    guard let (id, index) = Self.tabButton(key) else { return nil }
    guard action == kAXPressAction else { return .actionUnsupported }
    if state.staleTabButtons.contains(id) { return .invalidUIElement }
    state.calls[id, default: []].append(.pressTab(index))
    return .success
  }

  private static func tabButton(_ key: pid_t) -> (WindowID, Int)? {
    guard (tabButtonBase..<tabButtonEnd).contains(key) else { return nil }
    let offset = key - tabButtonBase
    return (WindowID(UInt32(offset / 100)), Int(offset % 100))
  }
}
