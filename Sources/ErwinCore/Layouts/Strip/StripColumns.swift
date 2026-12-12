import CoreGraphics

/// The strip's windows grouped into columns. Widths and positions are in thousandths of the
/// view, whole numbers so that whether a column fits is exact.
struct StripColumns: Equatable {
  static let viewWidth = 1000
  static let halfWidth = viewWidth / 2
  static let maxPerColumn = 4

  /// Window indices per column, left to right.
  let columns: [[Int]]
  /// Each column's width: `halfWidth` or `viewWidth`.
  let widths: [Int]

  /// Consecutive windows with the same column ID share a column, up to `maxPerColumn` (a hidden
  /// window coming back to a full column starts the next one); a window without one is a column
  /// of its own. A column is full if it holds one window and its ID is in `fullColumns`.
  init(columnIDs: [ColumnID?], fullColumns: Set<ColumnID>) {
    var columns: [[Int]] = []
    var widths: [Int] = []
    var index = 0
    while index < columnIDs.count {
      var end = index + 1
      if let id = columnIDs[index] {
        while end < columnIDs.count, columnIDs[end] == id, end - index < Self.maxPerColumn {
          end += 1
        }
      }
      columns.append(Array(index..<end))
      let isFull = end - index == 1 && columnIDs[index].map(fullColumns.contains) == true
      widths.append(isFull ? Self.viewWidth : Self.halfWidth)
      index = end
    }
    self.columns = columns
    self.widths = widths
  }

  /// The column that window `index` is in.
  func column(of index: Int) -> Int? {
    columns.firstIndex { $0.contains(index) }
  }

  /// Where `column` starts, counted from the strip's left end.
  func offset(of column: Int) -> Int {
    widths[..<column].reduce(0, +)
  }

  /// The columns in view when `start` is the leftmost one: as many whole columns as fit, and at
  /// least that one.
  func visible(from start: Int) -> Range<Int> {
    var end = start
    var used = 0
    while end < widths.count, end == start || used + widths[end] <= Self.viewWidth {
      used += widths[end]
      end += 1
    }
    return start..<end
  }

  /// The leftmost column after a change, starting from `previous`: scrolled just far enough to
  /// show the `focused` column whole, and never showing empty space past the strip's end.
  func fittedStart(previous: Int, focused: Int?) -> Int {
    guard !widths.isEmpty else { return 0 }
    var start = min(max(previous, 0), widths.count - 1)
    if let focused {
      if focused < start {
        start = focused
      } else if focused >= visible(from: start).upperBound {
        start = focused
        while start > 0, widths[(start - 1)...focused].reduce(0, +) <= Self.viewWidth {
          start -= 1
        }
      }
    }
    return clampedToEnd(start)
  }

  /// `start` moved left while the view reaches the last column and a column more on the left
  /// still fits, so the view never shows empty space after the strip's end.
  func clampedToEnd(_ start: Int) -> Int {
    var start = start
    while hasRoomOnTheLeft(start) { start -= 1 }
    return start
  }

  /// Whether the view starting at `start` reaches the last column with room for the column on
  /// its left too.
  private func hasRoomOnTheLeft(_ start: Int) -> Bool {
    start > 0 && visible(from: start).upperBound == widths.count
      && widths[(start - 1)...].reduce(0, +) <= Self.viewWidth
  }

  /// The columns the view can start at, left to right: where a swipe can settle.
  var starts: [Int] {
    widths.indices.filter { clampedToEnd($0) == $0 }
  }
}
