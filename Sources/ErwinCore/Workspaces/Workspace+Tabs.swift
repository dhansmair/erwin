/// Moving the focus through the tabs of a native tab group, and past them along the list.
extension Workspace {
  /// The tab beside the shown one in the group in front (`lastFocused`, floating or not); past the
  /// group's last (or first) tab, or for a window without tabs, the next (or previous) window, as
  /// `focus(_:skippingFloating:)` picks it. A group moved into shows its first tab going `next`
  /// and its last going `prev`, so `prev-tab` goes back where `next-tab` came from. `tabs` holds
  /// the tab positions read for `lastFocused` and `windowToEnter`; a window missing from it has
  /// none.
  @discardableResult
  package mutating func focus(
    _ target: TabTarget, tabs: [WindowID: TabPosition], skippingFloating: Bool
  ) -> TabFocus? {
    if let group = lastFocused, let index = Self.tab(target, beside: tabs[group]) {
      return .tab(index, group: group)
    }
    guard let window = focus(target.listTarget, skippingFloating: skippingFloating) else {
      return nil
    }
    return .window(window, tab: tabs[window].flatMap { Self.tabEntered(target, showing: $0) })
  }

  /// The tab a walk moving into a group shows: its first going `next`, its last going `prev`;
  /// `nil` when the group shows that one already.
  package static func tabEntered(_ target: TabTarget, showing shown: TabPosition) -> Int? {
    let entered = target == .next ? 0 : shown.count - 1
    return entered == shown.index ? nil : entered
  }

  /// Whether the walk leaves the group that shows `shown`: it has no tab beside it that way.
  package static func leavesGroup(_ target: TabTarget, showing shown: TabPosition?) -> Bool {
    tab(target, beside: shown) == nil
  }

  /// Whose tabs `focus(_:tabs:skippingFloating:)` needs besides `lastFocused`'s (`shown`): the
  /// window it moves to, unless the focus stays in its group; that window's app may not answer,
  /// so it is asked only when needed.
  package func windowToEnter(
    _ target: TabTarget, from shown: TabPosition?, skippingFloating: Bool
  ) -> WindowID? {
    guard Self.tab(target, beside: shown) == nil else { return nil }
    return window(at: target.listTarget, skippingFloating: skippingFloating)
  }

  private static func tab(_ target: TabTarget, beside shown: TabPosition?) -> Int? {
    guard let shown else { return nil }
    let index = shown.index + (target == .next ? 1 : -1)
    return (0..<shown.count).contains(index) ? index : nil
  }
}
