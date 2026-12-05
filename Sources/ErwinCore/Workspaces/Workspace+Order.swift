/// Moving the focus and windows along the list.
extension Workspace {
  /// Moves the focus to `window(at:skippingFloating:)`. Returns that window.
  @discardableResult
  package mutating func focus(_ target: ListTarget, skippingFloating: Bool) -> WindowID? {
    guard let window = window(at: target, skippingFloating: skippingFloating) else { return nil }
    setFocus(window)
    return window
  }

  /// The window `target` names, counted from `walkOrigin(skippingFloating:)` and wrapping
  /// around. From no window, `next` names the first and `prev` the last. `master` is the first
  /// tiled window, or the first of all in a layout that tiles none.
  package func window(at target: ListTarget, skippingFloating: Bool) -> WindowID? {
    let order = focusOrder(skippingFloating: skippingFloating)
    guard !order.isEmpty else { return nil }
    let origin = walkOrigin(in: order).flatMap(order.firstIndex)
    switch target {
    case .main:
      return placesWindows ? windows.first : order.first
    case .next:
      return order[origin.map { $0.stepped(by: 1, wrappingAt: order.count) } ?? 0]
    case .prev:
      return order[origin.map { $0.stepped(by: -1, wrappingAt: order.count) } ?? order.count - 1]
    }
  }

  /// The window `next` and `prev` count from: the last focused one, unless it floats and
  /// floating windows are skipped, then the tiled one focused before it.
  package func walkOrigin(skippingFloating: Bool) -> WindowID? {
    walkOrigin(in: focusOrder(skippingFloating: skippingFloating))
  }

  private func walkOrigin(in order: [WindowID]) -> WindowID? {
    lastFocused.flatMap { order.contains($0) ? $0 : nil } ?? focused
  }

  /// The windows focus walks, in list order: every member whose app isn't hidden, or only the
  /// tiled ones. A layout that places no windows tiles none, so there every one counts alike,
  /// floated by the user or not.
  private func focusOrder(skippingFloating: Bool) -> [WindowID] {
    skippingFloating && placesWindows ? windows : members.filter(shows)
  }

  /// Swaps the focused window with its neighbour (wrapping) or with the master. If the focused
  /// window already is the master, `master` swaps it with the second window. The focused window
  /// keeps focus and moves with it. Returns false if there is nothing to swap.
  @discardableResult
  package mutating func swap(_ target: ListTarget) -> Bool {
    guard windows.count >= 2, let current = focusedIndex else { return false }
    let other: Int
    switch target {
    case .next: other = (current + 1) % windows.count
    case .prev: other = (current - 1 + windows.count) % windows.count
    case .main: other = current == 0 ? 1 : 0
    }
    swapSlots(current, other)
    return true
  }

  /// Swaps two windows' slots, whatever has focus; focus stays on the window it was on. Returns
  /// false if either window isn't in the list or they are the same window.
  @discardableResult
  package mutating func swap(_ first: WindowID, with second: WindowID) -> Bool {
    guard first != second, let firstIndex = windows.firstIndex(of: first),
      let secondIndex = windows.firstIndex(of: second)
    else { return false }
    swapSlots(firstIndex, secondIndex)
    return true
  }
}
