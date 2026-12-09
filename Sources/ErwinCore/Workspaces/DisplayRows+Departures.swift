extension DisplayRows {
  /// Every workspace forgets where the windows not in `open` were sent away from.
  package mutating func forgetDepartures(keepingOnly open: Set<WindowID>) {
    for position in entries.indices {
      for index in self[position].indices {
        self[position][index].forgetDepartures(keepingOnly: open)
      }
    }
  }
}
