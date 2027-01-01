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

  /// Puts `window` at `position` of the page's windows: in a column of its own while the page
  /// needs more columns, else below the window before it. A column that gets too high passes a
  /// window on to the next column, and so on up to the nearest one with room: on the left if there
  /// is one, else on the right, else a new column in front. With no room anywhere the column is
  /// just higher.
  mutating func insert(_ window: WindowID, at position: Int, limits: PageLimits) {
    let before = position > 0 ? place(at: position - 1) : nil
    let column = before?.column ?? 0
    guard columns.count >= limits.fewestColumns(for: windows.count + 1) else {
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
