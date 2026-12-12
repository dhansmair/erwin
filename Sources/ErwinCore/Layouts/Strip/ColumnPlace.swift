/// Where a window sits in the strip: its column's width, and its place among the column's windows.
package struct ColumnPlace: Equatable, Sendable, CustomStringConvertible {
  /// In thousandths of the view.
  package let width: Int
  /// 0 for the top window.
  package let position: Int
  package let count: Int

  package var isFull: Bool { width == StripColumns.viewWidth }

  package var description: String {
    guard count > 1 else { return widthName }
    return "\(widthName), \(Self.ordinal(position + 1)) of \(count) in its column"
  }

  private var widthName: String {
    switch width {
    case StripColumns.viewWidth: "full"
    case StripColumns.halfWidth: "half"
    default:
      width.isMultiple(of: 10) ? "\(width / 10)%" : "\(width / 10).\(width % 10)%"
    }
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
