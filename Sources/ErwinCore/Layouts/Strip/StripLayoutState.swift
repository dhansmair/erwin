import CoreGraphics

/// The strip's columns, as runs of the list: each window may hold the `ColumnID` of its column,
/// and consecutive windows holding the same one share it. A window without one is a half column
/// of its own.
package struct StripLayoutState: LayoutState {
  package static let maxPerColumn = StripColumns.maxPerColumn

  private var columnOf: [WindowID: ColumnID]
  private var fullColumns: Set<ColumnID>

  package init() {
    self.init(columnOf: [:], fullColumns: [])
  }

  private init(columnOf: [WindowID: ColumnID], fullColumns: Set<ColumnID>) {
    self.columnOf = columnOf
    self.fullColumns = fullColumns
  }

  /// Windows sharing a column are listed together, and `full` windows each make a full column.
  init(columns: [[WindowID]], full: Set<WindowID> = []) {
    self.init()
    for members in columns where members.count > 1 {
      let id = newColumnID()
      for windowID in members { columnOf[windowID] = id }
    }
    for windowID in full { makeFull(windowID) }
  }

  func columns(of windows: [WindowID]) -> StripColumns {
    StripColumns(columnIDs: windows.map { columnOf[$0] }, fullColumns: fullColumns)
  }

  /// The columns of `windows`, and which one `windowID` is in.
  private func locate(
    _ windowID: WindowID, in windows: [WindowID]
  ) -> (columns: StripColumns, column: Int)? {
    let columns = columns(of: windows)
    guard let index = windows.firstIndex(of: windowID), let column = columns.column(of: index)
    else { return nil }
    return (columns, column)
  }

  package func place(of windowID: WindowID, in windows: [WindowID]) -> ColumnPlace? {
    guard let (columns, column) = locate(windowID, in: windows) else { return nil }
    let members = columns.columns[column]
    return ColumnPlace(
      isFull: columns.widths[column] == StripColumns.viewWidth,
      position: members.firstIndex { windows[$0] == windowID } ?? 0, count: members.count)
  }

  /// One step down the ladder: a full column turns half; a half one pulls in the next column's
  /// top window.
  package mutating func shrink(_ windowID: WindowID, in windows: [WindowID]) -> ColumnChange {
    guard let (columns, column) = locate(windowID, in: windows) else { return .notInList }
    if columns.widths[column] == StripColumns.viewWidth {
      if let id = columnOf[windowID] { fullColumns.remove(id) }
      return .changed
    }
    let members = columns.columns[column]
    guard members.count < Self.maxPerColumn else { return .columnFull }
    guard columns.columns.indices.contains(column + 1) else { return .nothingToPullIn }
    let id = columnOf[windows[members[0]]] ?? newColumnID()
    for member in members { columnOf[windows[member]] = id }
    let pulled = columns.columns[column + 1][0]
    columnOf[windows[pulled]] = id
    separate(from: id, startingAt: pulled + 1, in: windows)
    forgetUnusedFullColumns()
    return .changed
  }

  /// Gives the run of windows holding `id` from `start` on an ID of its own. A part of the column
  /// apart from it (split by a window put inside it in another layout, a window dragged away, a
  /// hidden one let apart by `grow`) would otherwise join it once the window between is pulled in.
  private mutating func separate(from id: ColumnID, startingAt start: Int, in windows: [WindowID]) {
    let fresh = newColumnID()
    var index = start
    while index < windows.count, columnOf[windows[index]] == id {
      columnOf[windows[index]] = fresh
      index += 1
    }
  }

  /// One step up the ladder: the column lets its bottom window out as a half column of its own;
  /// a single half window turns full.
  package mutating func grow(_ windowID: WindowID, in windows: [WindowID]) -> ColumnChange {
    guard let (columns, column) = locate(windowID, in: windows) else { return .notInList }
    guard columns.widths[column] != StripColumns.viewWidth else { return .alreadyFull }
    let members = columns.columns[column]
    if let bottom = members.last, members.count > 1 {
      columnOf[windows[bottom]] = nil
    } else {
      makeFull(windowID)
    }
    return .changed
  }

  /// Whether `windowID` holds the column ID of `other`'s column.
  func isInColumn(_ windowID: WindowID, with other: WindowID) -> Bool {
    columnOf[windowID] != nil && columnOf[windowID] == columnOf[other]
  }

  /// Trades the two windows' columns, so the columns stay where they are and the windows move
  /// through them.
  package mutating func swap(_ first: WindowID, _ second: WindowID) {
    let firstColumn = columnOf[first]
    columnOf[first] = columnOf[second]
    columnOf[second] = firstColumn
  }

  /// The window leaves its column, and the column one shorter.
  package mutating func remove(_ windowID: WindowID, from windows: [WindowID]) {
    columnOf[windowID] = nil
    forgetUnusedFullColumns()
  }

  mutating func replace(_ old: WindowID, with new: WindowID) {
    columnOf[new] = columnOf.removeValue(forKey: old)
  }

  /// The window arrives as a column of its own: full if it was a full column, else half.
  package mutating func adopt(_ windowID: WindowID, from other: StripLayoutState) {
    columnOf[windowID] = nil
    guard let id = other.columnOf[windowID], other.fullColumns.contains(id) else {
      forgetUnusedFullColumns()
      return
    }
    makeFull(windowID)
  }

  /// A fresh ID, so a hidden window that shared the old one doesn't come back into a full column.
  private mutating func makeFull(_ windowID: WindowID) {
    let id = newColumnID()
    columnOf[windowID] = id
    fullColumns.insert(id)
  }

  private func newColumnID() -> ColumnID {
    ColumnID((columnOf.values.max()?.value ?? 0) + 1)
  }

  private mutating func forgetUnusedFullColumns() {
    fullColumns.formIntersection(columnOf.values)
  }
}

extension StripLayoutState: Codable {
  private struct SavedColumn: Codable {
    let id: WindowID
    let column: ColumnID
  }

  /// How sizes were saved before the strip had columns.
  private struct SavedSize: Codable {
    let id: WindowID
    let size: String
  }

  private enum CodingKeys: String, CodingKey {
    case columns, full, sizes
  }

  /// The columns are a list, ordered by window, since JSON keys must be strings. A file from
  /// before columns keeps its `full` windows; its quarter pairs come back as halves, as pairing
  /// them needs the window order.
  package init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    if let saved = try container.decodeIfPresent([SavedSize].self, forKey: .sizes) {
      self.init(columns: [], full: Set(saved.filter { $0.size == "full" }.map(\.id)))
      return
    }
    let saved = try container.decodeIfPresent([SavedColumn].self, forKey: .columns) ?? []
    self.init(
      columnOf: Dictionary(
        saved.map { ($0.id, $0.column) }, uniquingKeysWith: { first, _ in first }),
      fullColumns: Set(try container.decodeIfPresent([ColumnID].self, forKey: .full) ?? []))
  }

  package func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    let saved = columnOf.sorted { $0.key < $1.key }.map {
      SavedColumn(id: $0.key, column: $0.value)
    }
    try container.encode(saved, forKey: .columns)
    try container.encode(fullColumns.sorted(), forKey: .full)
  }
}
