/// Moving the focus through the tabs of a native tab group, and past them along the list.
extension Workspace {
  /// The tab beside the shown one in the focused window's group; past the group's last (or
  /// first) tab, or for a window without tabs, the next (or previous) window in the list, as
  /// `focus(_:)` picks it. A group moved into shows its first tab going `next` and its last going
  /// `prev`, so `prev-tab` goes back where `next-tab` came from. `tabs` holds the tab positions
  /// of `windowsWithTabsRead(for:)`; a window missing from it has no tabs.
  @discardableResult
  package mutating func focus(_ target: TabTarget, tabs: [WindowID: TabPosition]) -> TabFocus? {
    if let focused, let shown = tabs[focused] {
      let index = shown.index + (target == .next ? 1 : -1)
      if (0..<shown.count).contains(index) { return .tab(index, group: focused) }
    }
    guard let window = focus(target.listTarget) else { return nil }
    guard let shown = tabs[window] else { return .window(window, tab: nil) }
    let entered = target == .next ? 0 : shown.count - 1
    return .window(window, tab: entered == shown.index ? nil : entered)
  }

  /// The windows whose tabs `focus(_:tabs:)` needs: the focused one and the one it may move to.
  package func windowsWithTabsRead(for target: TabTarget) -> [WindowID] {
    var read = focused.map { [$0] } ?? []
    if let neighbour = window(at: target.listTarget), !read.contains(neighbour) {
      read.append(neighbour)
    }
    return read
  }
}
