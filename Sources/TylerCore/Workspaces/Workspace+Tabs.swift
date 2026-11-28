/// Moving the focus through the tabs of a native tab group, and past them along the list.
extension Workspace {
  /// The tab beside the shown one in the focused window's group; past the group's last (or
  /// first) tab, or for a window without tabs, the next (or previous) window in the list, as
  /// `focus(_:)` picks it, on the tab it shows.
  @discardableResult
  package mutating func focus(_ target: TabTarget, shown tabs: TabPosition?) -> TabFocus? {
    if let focused, let tabs {
      let index = tabs.index + (target == .next ? 1 : -1)
      if (0..<tabs.count).contains(index) { return .tab(index, group: focused) }
    }
    return focus(target.listTarget).map(TabFocus.window)
  }
}
