/// One page of the `pages` layout: columns of windows side by side. A size belongs to its place, so
/// windows that move through the places don't take it along.
struct Page: Codable, Equatable, Sendable {
  struct Row: Codable, Equatable, Sendable {
    var window: WindowID
    var height: Double
  }

  struct Column: Codable, Equatable, Sendable {
    var width: Double
    var rows: [Row]
  }

  private(set) var columns: [Column]

  init(columns: [Column]) {
    self.columns = columns
  }

  /// A page with one window.
  init(_ window: WindowID) {
    columns = [Column(width: 1, rows: [Row(window: window, height: 1)])]
  }

  var windows: [WindowID] {
    columns.flatMap { $0.rows.map(\.window) }
  }

  /// Puts `window` at `position` of the page's windows: in a column of its own beside a lone
  /// window or while the page needs more columns, else below the window before it. A column that gets too high passes a
  /// window on to the next column, and so on up to the nearest one with room: on the left if there
  /// is one, else on the right, else a new column in front. With no room anywhere the column is
  /// just higher.
  mutating func insert(_ window: WindowID, at position: Int, limits: PageLimits) {
    let before = position > 0 ? place(at: position - 1) : nil
    let column = before?.column ?? 0
    let isBesideLoneWindow = windows.count == 1 && limits.columns > 1
    guard !isBesideLoneWindow, columns.count >= limits.fewestColumns(for: windows.count + 1) else {
      columns.insert(
        Column(width: columns[column].width, rows: [Row(window: window, height: 1)]),
        at: before.map { $0.column + 1 } ?? 0)
      return
    }
    let isCrowded = columns[column].rows.count >= limits.rows
    let neighbour = columns[column].rows[before?.row ?? 0]
    columns[column].rows.insert(
      Row(window: window, height: neighbour.height), at: before.map { $0.row + 1 } ?? 0)
    if isCrowded { makeRoom(in: column, limits: limits) }
  }

  private mutating func makeRoom(in crowded: Int, limits: PageLimits) {
    let hasRoom = { (column: Column) in column.rows.count < limits.rows }
    if let left = columns[..<crowded].lastIndex(where: hasRoom) {
      for column in stride(from: crowded, to: left, by: -1) { passFirstRow(of: column) }
    } else if let right = columns[(crowded + 1)...].firstIndex(where: hasRoom) {
      for column in crowded..<right { passLastRow(of: column) }
    } else if columns.count < limits.columns {
      columns.insert(Column(width: columns[0].width, rows: []), at: 0)
      for column in stride(from: crowded + 1, to: 0, by: -1) { passFirstRow(of: column) }
    }
  }

  /// To the bottom of the column before.
  private mutating func passFirstRow(of column: Int) {
    var row = columns[column].rows.removeFirst()
    row.height = columns[column - 1].rows.last?.height ?? 1
    columns[column - 1].rows.append(row)
  }

  /// To the top of the column after.
  private mutating func passLastRow(of column: Int) {
    var row = columns[column].rows.removeLast()
    row.height = columns[column + 1].rows.first?.height ?? 1
    columns[column + 1].rows.insert(row, at: 0)
  }

  /// The others stay in their columns if those are enough. If not, the nearest stack gives up a
  /// place, and the windows between move up.
  mutating func remove(_ window: WindowID, limits: PageLimits) {
    guard let column = columns.firstIndex(where: { $0.rows.contains { $0.window == window } })
    else { return }
    guard columns[column].rows.count == 1 else {
      columns[column].rows.removeAll { $0.window == window }
      return
    }
    let remaining = windows.filter { $0 != window }
    guard columns.count <= limits.fewestColumns(for: remaining.count),
      let stack = nearestStack(to: column)
    else {
      columns.remove(at: column)
      return
    }
    if stack < column {
      columns[stack].rows.removeLast()
    } else {
      columns[stack].rows.removeFirst()
    }
    fill(remaining)
  }

  /// The one on the left of two as near.
  private func nearestStack(to column: Int) -> Int? {
    let stacks = columns.indices.filter { columns[$0].rows.count > 1 }
    return stacks.min { abs($0 - column) < abs($1 - column) }
  }

  /// The columns past the last one allowed go under it.
  mutating func limitColumns(to count: Int) {
    while columns.count > count {
      let rows = columns.removeLast().rows
      let height = columns[columns.count - 1].rows.last?.height ?? 1
      columns[columns.count - 1].rows += rows.map { Row(window: $0.window, height: height) }
    }
  }

  mutating func replace(_ old: WindowID, with new: WindowID) {
    fill(windows.map { $0 == old ? new : $0 })
  }

  /// The places stay and hold `windows` in order.
  private mutating func fill(_ windows: [WindowID]) {
    var windows = windows.makeIterator()
    for column in columns.indices {
      for row in columns[column].rows.indices {
        guard let window = windows.next() else { return }
        columns[column].rows[row].window = window
      }
    }
  }

  private func place(at position: Int) -> (column: Int, row: Int)? {
    var first = 0
    for (column, rows) in columns.map(\.rows).enumerated() {
      if position < first + rows.count { return (column, position - first) }
      first += rows.count
    }
    return nil
  }
}

/// What `grow`, `shrink` and a move do on a page.
extension Page {
  enum Growth {
    case none
    case onThePage
    /// The page to put on that side takes what left this one.
    case onto(Page, Side)
  }

  /// Whether the page can do with a column less.
  func canLoseColumn(_ limits: PageLimits) -> Bool {
    columns.count > limits.fewestColumns(for: windows.count)
  }

  /// Makes room for the column of `window`. Its bottom window goes to a free column, or to the one
  /// beside. Else the outer column leaves the page, the last one first, and with no other column
  /// the bottom window does.
  mutating func grow(_ window: WindowID, limits: PageLimits) -> Growth {
    guard let (column, row) = place(of: window) else { return .none }
    let bottom = columns[column].rows.count - 1
    var growth = Growth.onThePage
    if bottom > 0, columns.count < limits.columns {
      split(column, at: bottom)
    } else if row < bottom, column + 1 < columns.count {
      passLastRow(of: column)
    } else if column + 1 < columns.count {
      growth = .onto(Page(columns: [columns.removeLast()]), .right)
    } else if bottom == 0, column > 0 {
      growth = .onto(Page(columns: [columns.removeFirst()]), .left)
    } else if bottom > 0 {
      growth = .onto(Page(columns[column].rows.removeLast().window), .right)
    } else {
      return .none
    }
    while let column = place(of: window)?.column, columns[column].rows.count > 1,
      columns.count < limits.fewestColumns(for: windows.count)
    {
      split(column, at: columns[column].rows.count - 1)
    }
    return growth
  }

  /// A page left as one stack has enough columns again, opened at its top, or at its bottom if it
  /// lies before the page in use.
  mutating func open(atBottom: Bool, limits: PageLimits) {
    while columns.count < limits.fewestColumns(for: windows.count),
      let stack = atBottom
        ? columns.lastIndex(where: { $0.rows.count > 1 })
        : columns.firstIndex(where: { $0.rows.count > 1 })
    {
      split(stack, at: atBottom ? columns[stack].rows.count - 1 : 1)
    }
  }

  /// The windows from `row` on get a column of their own.
  private mutating func split(_ column: Int, at row: Int) {
    let rows = Array(columns[column].rows[row...])
    columns[column].rows.removeSubrange(row...)
    columns.insert(Column(width: columns[column].width, rows: rows), at: column + 1)
  }

  /// The top window of a column, which goes if that was its only one.
  mutating func takeFirst(of column: Int) -> WindowID {
    let window = columns[column].rows.removeFirst().window
    if columns[column].rows.isEmpty { columns.remove(at: column) }
    return window
  }

  mutating func takeFirstColumn() -> Column { columns.removeFirst() }

  /// On that side of the others, as wide as the one beside it.
  mutating func add(_ column: Column, on side: Side) {
    let beside = side == .left ? columns.first : columns.last
    let added = Column(width: beside?.width ?? 1, rows: column.rows)
    columns.insert(added, at: side == .left ? 0 : columns.count)
  }

  mutating func put(_ window: WindowID, in column: Int, atTop: Bool) {
    let beside = atTop ? columns[column].rows.first : columns[column].rows.last
    columns[column].rows.insert(
      Row(window: window, height: beside?.height ?? 1),
      at: atTop ? 0 : columns[column].rows.count)
  }

  /// The windows of two columns change sides; the widths stay.
  mutating func tradeColumns(_ first: Int, _ second: Int) {
    let rows = columns[first].rows
    columns[first].rows = columns[second].rows
    columns[second].rows = rows
  }

  /// To the top or bottom of its column, past the others there; the places stay.
  mutating func shift(_ window: WindowID, toTop: Bool) {
    guard let (column, _) = place(of: window) else { return }
    let others = columns[column].rows.map(\.window).filter { $0 != window }
    arrange(toTop ? [window] + others : others + [window], in: column)
  }

  mutating func arrange(_ windows: [WindowID], in column: Int) {
    for (row, window) in windows.enumerated() { columns[column].rows[row].window = window }
  }

  /// The window at the edge of its column goes to that side on the page: to a free column of its
  /// own, or into the column beside. Returns whether there was either.
  mutating func move(_ window: WindowID, _ side: Side, limits: PageLimits) -> Bool {
    guard let (column, row) = place(of: window) else { return false }
    let isAlone = columns[column].rows.count == 1
    if !isAlone, columns.count < limits.columns {
      columns[column].rows.remove(at: row)
      columns.insert(
        Column(width: columns[column].width, rows: [Row(window: window, height: 1)]),
        at: side == .left ? column : column + 1)
      return true
    }
    let beside = column + side.step
    guard columns.indices.contains(beside) else { return false }
    columns[column].rows.remove(at: row)
    put(window, in: beside, atTop: side == .right)
    if isAlone { columns.remove(at: column) }
    return true
  }

  /// The windows under the top one of the first column go onto the next column. Returns whether
  /// there were both.
  mutating func clearFirstColumn() -> Bool {
    guard columns.count > 1, columns[0].rows.count > 1 else { return false }
    for row in columns[0].rows[1...].reversed() { put(row.window, in: 1, atTop: true) }
    columns[0].rows.removeSubrange(1...)
    return true
  }

  mutating func trade(_ first: WindowID, _ second: WindowID) {
    fill(windows.map { $0 == first ? second : $0 == second ? first : $0 })
  }

  func place(of window: WindowID) -> (column: Int, row: Int)? {
    for (number, column) in columns.enumerated() {
      if let row = column.rows.firstIndex(where: { $0.window == window }) { return (number, row) }
    }
    return nil
  }
}
