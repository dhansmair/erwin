/// Names a column of the strip. Consecutive windows holding the same one share that column.
package struct ColumnID: Hashable, Comparable, Codable, Sendable {
  let value: Int

  init(_ value: Int) {
    self.value = value
  }

  package static func < (lhs: ColumnID, rhs: ColumnID) -> Bool {
    lhs.value < rhs.value
  }

  package init(from decoder: any Decoder) throws {
    value = try decoder.singleValueContainer().decode(Int.self)
  }

  package func encode(to encoder: any Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(value)
  }
}
