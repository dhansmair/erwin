import CoreGraphics

/// The strip's windows grouped into columns. Widths and positions are in thousandths of the
/// view, whole numbers so that whether a column fits is exact.
struct StripColumns: Equatable {
  static let viewWidth = 1000
  static let halfWidth = viewWidth / 2
  static let maxPerColumn = 4

  /// Window indices per column, left to right.
  let columns: [[Int]]
  /// Each column's width.
  let widths: [Int]
  /// Where each column starts, and after them where the strip ends.
  private let offsets: [Int]

  /// Consecutive windows with the same column ID share a column, up to `maxPerColumn` (a hidden
  /// window coming back to a full column starts the next one); a window without one is a column
  /// of its own. A column is as wide as `widths` says for its ID, else half.
  init(columnIDs: [ColumnID?], widths columnWidths: [ColumnID: Int]) {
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
      widths.append(columnIDs[index].flatMap { columnWidths[$0] } ?? Self.halfWidth)
      index = end
    }
    self.columns = columns
    self.widths = widths
    offsets = widths.reduce(into: [0]) { offsets, width in
      offsets.append(offsets[offsets.count - 1] + width)
    }
  }

  /// The column that window `index` is in.
  func column(of index: Int) -> Int? {
    columns.firstIndex { $0.contains(index) }
  }

  /// Where `column` starts, counted from the strip's left end.
  func offset(of column: Int) -> Int {
    offsets[column]
  }

  /// The view's anchor by column, from one by window index; the first column's start if the
  /// window is in none.
  func columnView(of view: ViewAnchor<Int>) -> ViewAnchor<Int> {
    view.flatMap(column(of:)) ?? .start(0)
  }

  /// The view's anchor by the index of its column's first window, from one by column.
  func windowView(of view: ViewAnchor<Int>) -> ViewAnchor<Int> {
    view.map { columns[$0][0] }
  }

  /// Where the view's left edge is, counted from the strip's left end.
  func position(of view: ViewAnchor<Int>) -> Int {
    switch view {
    case .start(let column): offset(of: column)
    case .end(let column): offset(of: column) + widths[column] - Self.viewWidth
    }
  }

  /// The columns wholly in a view whose left edge is at `position`.
  func visible(at position: Int) -> Range<Int> {
    let inView = widths.indices.filter { column in
      offset(of: column) >= position
        && offset(of: column) + widths[column] <= position + Self.viewWidth
    }
    guard let first = inView.first, let last = inView.last else { return 0..<0 }
    return first..<(last + 1)
  }

  /// The view after a change, from `previous`, showing the `focused` column whole. Where whole
  /// columns that fill the view exactly show it, the nearest such view; otherwise scrolled just
  /// far enough, its left edge at the view's left edge if it was to the left, its right edge at
  /// the view's right edge if it was to the right, and the column beyond it cut.
  func fitted(previous: ViewAnchor<Int>, focused: Int?) -> ViewAnchor<Int> {
    let view = clamped(previous)
    guard let focused, widths.indices.contains(focused) else { return view }
    let position = position(of: view)
    let nearest: ViewAnchor<Int>
    if offset(of: focused) < position {
      nearest = .start(focused)
    } else if offset(of: focused) + widths[focused] > position + Self.viewWidth {
      nearest = .end(focused)
    } else {
      return view
    }
    return clamped(wholeView(showing: focused, near: clamped(nearest)) ?? nearest)
  }

  /// Of the views that start at a column and end where another ends, the one nearest `view` that
  /// shows `column` whole.
  private func wholeView(showing column: Int, near view: ViewAnchor<Int>) -> ViewAnchor<Int>? {
    let target = position(of: view)
    let starts = widths.indices.filter { start in
      offset(of: start) <= offset(of: column)
        && offset(of: column) + widths[column] <= offset(of: start) + Self.viewWidth
        && offsets.contains(offset(of: start) + Self.viewWidth)
    }
    return starts.min { abs(offset(of: $0) - target) < abs(offset(of: $1) - target) }
      .map { .start($0) }
  }

  /// `view`, kept from showing empty space before the strip's first column or after its last.
  /// An end that lies where a column starts is that column's start, so each view has one name.
  func clamped(_ view: ViewAnchor<Int>) -> ViewAnchor<Int> {
    guard let last = widths.indices.last else { return .start(0) }
    let view = view.map { min(max($0, 0), last) }
    let end = offset(of: last) + widths[last] - Self.viewWidth
    let position = position(of: view)
    if end <= 0 || position <= 0 { return .start(0) }
    if position >= end { return canonical(.end(last)) }
    return canonical(view)
  }

  private func canonical(_ view: ViewAnchor<Int>) -> ViewAnchor<Int> {
    guard case .end = view else { return view }
    let position = position(of: view)
    return widths.indices.first { offset(of: $0) == position }.map { .start($0) } ?? view
  }

  /// Where a swipe can settle, left to right: every column's start, kept within the strip's
  /// ends, and the `current` view if it rests at a column's end.
  func restingViews(current: ViewAnchor<Int>) -> [ViewAnchor<Int>] {
    var views: [ViewAnchor<Int>] = []
    for column in widths.indices {
      let view = clamped(.start(column))
      if views.last != view { views.append(view) }
    }
    let current = clamped(current)
    guard !views.isEmpty, !views.contains(current) else { return views }
    let index = views.firstIndex { position(of: $0) > position(of: current) } ?? views.count
    views.insert(current, at: index)
    return views
  }
}
