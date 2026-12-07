extension DisplayRows {
  /// The number of the workspace `target` names, seen from workspace `number`. `prev` and `next`
  /// step through every display's row, display after display, so past the last workspace of a
  /// display comes the first of the next one; they wrap from the last display to the first.
  package func number(of target: WorkspaceTarget, from number: Int) -> Int? {
    let numbers = entries.flatMap(\.row.numbers)
    switch target {
    case .number(let wanted): return numbers.contains(wanted) ? wanted : nil
    case .prev, .next:
      guard let position = numbers.firstIndex(of: number) else { return nil }
      let step = target == .next ? 1 : -1
      return numbers[position.stepped(by: step, wrappingAt: numbers.count)]
    }
  }
}
