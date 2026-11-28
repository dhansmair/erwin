/// Moving the focus through the tabs of a native tab group, and past them along the list.
extension Workspace {
  /// The tab beside the shown one in the focused window's group; past the group's last (or
  /// first) tab, or for a window without tabs, the next (or previous) window in the list, as
  /// `focus(_:)` picks it. A group moved into shows its first tab going `next` and its last going
  /// `prev`, so `prev-tab` goes back where `next-tab` came from. `tabs` holds the tab positions
  /// of `windowsWithTabsRead(for:)`; a window missing from it has no tabs.
  @discardableResult
  package mutating func focus(_ target: TabTarget, tabs: [WindowID: TabPosition]) -> TabFocus? {
    if let focused, let index = Self.tab(target, beside: tabs[focused]) {
      return .tab(index, group: focused)
    }
    guard let window = focus(target.listTarget) else { return nil }
    guard let shown = tabs[window] else { return .window(window, tab: nil) }
    let entered = target == .next ? 0 : shown.count - 1
    return .window(window, tab: entered == shown.index ? nil : entered)
  }

  /// Whose tabs `focus(_:tabs:)` needs besides the focused window's (`shown`): the window it
  /// moves to, unless the focus stays in its group; that window's app may not answer, so it is
  /// asked only when needed.
  package func windowToEnter(_ target: TabTarget, from shown: TabPosition?) -> WindowID? {
    Self.tab(target, beside: shown) == nil ? window(at: target.listTarget) : nil
  }

  private static func tab(_ target: TabTarget, beside shown: TabPosition?) -> Int? {
    guard let shown else { return nil }
    let index = shown.index + (target == .next ? 1 : -1)
    return (0..<shown.count).contains(index) ? index : nil
  }
}
