package enum Side: String, Codable, CaseIterable, Sendable {
  case left, right

  var opposite: Side { self == .left ? .right : .left }

  /// Along the list, or the columns.
  var step: Int { self == .left ? -1 : 1 }
}
