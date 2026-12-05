/// Moving the focus through the tabs of a native tab group, and past them along the list.
extension Workspace {
  /// The tab beside the shown one in the group focus walks from (`walkOrigin`); past the group's
  /// last (or first) tab, or for a window without tabs, the next (or previous) window, as
  /// `focus(_:skippingFloating:)` picks it. A group moved into shows its first tab going `next`
  /// and its last going `prev`, so `prev-tab` goes back where `next-tab` came from. `tabs` holds
  /// the tab positions read for the origin and `windowToEnter`; a window missing from it has none.
  @discardableResult
  package mutating func focus(
    _ target: TabTarget, tabs: [WindowID: TabPosition], skippingFloating: Bool
  ) -> TabFocus? {
    if let origin = walkOrigin(skippingFloating: skippingFloating),
      let index = Self.tab(target, beside: tabs[origin])
    {
      return .tab(index, group: origin)
    }
    guard let window = focus(target.listTarget, skippingFloating: skippingFloating) else {
      return nil
    }
    guard let shown = tabs[window] else { return .window(window, tab: nil) }
    let entered = target == .next ? 0 : shown.count - 1
    return .window(window, tab: entered == shown.index ? nil : entered)
  }

  /// Whose tabs `focus(_:tabs:skippingFloating:)` needs besides the shown group's (`shown`): the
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
