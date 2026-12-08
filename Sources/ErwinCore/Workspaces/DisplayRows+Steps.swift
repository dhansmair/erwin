extension DisplayRows {
  /// The number of the workspace `target` names, seen from workspace `number`. `prev` and `next`
  /// step through the row of `number`'s display (`.display`), or through every display's row,
  /// display after display, wrapping from the last display to the first (`.all`); `.workspace`
  /// reaches no other workspace. A number names itself, whatever the scope.
  package func number(of target: WorkspaceTarget, within scope: StepScope, from number: Int)
    -> Int?
  {
    if case .number(let wanted) = target { return location(ofNumber: wanted) == nil ? nil : wanted }
    let numbers = numbers(within: scope, around: number)
    guard let position = numbers.firstIndex(of: number) else { return nil }
    return numbers[position.stepped(by: target == .next ? 1 : -1, wrappingAt: numbers.count)]
  }

  /// Where `window focus next` or `prev` goes from the focused workspace's current window. Past
  /// its last (or first) window it goes on to the next (or previous) workspace within `scope`
  /// that has a window, skipping empty ones, and enters it at its first (or last) window; with
  /// none, it stays in the workspace. From an empty workspace it goes on at once.
  package func windowStep(_ target: ListTarget, within scope: StepScope, skippingFloating: Bool)
    -> WindowStep
  {
    let current = focused.current
    let leaves =
      current.entryWindow(target, skippingFloating: skippingFloating) == nil
      || current.wraps(target, skippingFloating: skippingFloating)
    guard scope != .workspace, target != .main, leaves else { return .inWorkspace }
    let start = focused.number(at: focused.currentIndex)
    let direction: WorkspaceTarget = target == .next ? .next : .prev
    var number = start
    while let following = self.number(of: direction, within: scope, from: number),
      following != start
    {
      number = following
      guard let location = location(ofNumber: number) else { break }
      let workspace = self[location.position][location.index]
      if let window = workspace.entryWindow(target, skippingFloating: skippingFloating) {
        return .onWorkspace(number: number, window: window)
      }
    }
    return .inWorkspace
  }

  /// The workspaces `prev` and `next` step through from `number`, in order.
  private func numbers(within scope: StepScope, around number: Int) -> [Int] {
    switch scope {
    case .workspace: return []
    case .display:
      guard let location = location(ofNumber: number) else { return [] }
      return entries[location.position].row.numbers
    case .all: return entries.flatMap(\.row.numbers)
    }
  }
}
