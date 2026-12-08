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
