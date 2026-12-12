/// Where a window sits in the strip: its column's width, and its place among the column's windows.
package struct ColumnPlace: Equatable, Sendable, CustomStringConvertible {
  package let isFull: Bool
  /// 0 for the top window.
  package let position: Int
  package let count: Int

  package var description: String {
    if isFull { return "full" }
    guard count > 1 else { return "half" }
    return "half, \(Self.ordinal(position + 1)) of \(count) in its column"
  }

  private static func ordinal(_ number: Int) -> String {
    switch number {
    case 1: "1st"
    case 2: "2nd"
    case 3: "3rd"
    default: "\(number)th"
    }
  }
}
