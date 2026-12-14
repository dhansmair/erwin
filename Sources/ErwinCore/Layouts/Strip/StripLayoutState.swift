import CoreGraphics

/// The strip's columns, as runs of the list: each window may hold the `ColumnID` of its column,
/// and consecutive windows holding the same one share it. A window without one is a half column
/// of its own. A column's width and the heights of its rows belong to its ID.
package struct StripLayoutState: LayoutState {
  package static let maxPerColumn = StripColumns.maxPerColumn
  /// In thousandths of the view: a column a resize makes narrower than this keeps this much, so
  /// it stays wide enough to grab again.
  private static let widthRange = 100...StripColumns.viewWidth

  private var columnOf: [WindowID: ColumnID]
  /// Widths other than half.
  private var widths: [ColumnID: Int]
  /// The heights of the column's rows, top to bottom; rows without one weigh 1.
  private var rowWeights: [ColumnID: [Double]]

  package init() {
    self.init(columnOf: [:], widths: [:], rowWeights: [:])
  }

  private init(
    columnOf: [WindowID: ColumnID], widths: [ColumnID: Int], rowWeights: [ColumnID: [Double]]
  ) {
    self.columnOf = columnOf
    self.widths = [:]
    self.rowWeights = rowWeights
    for (id, width) in widths { setWidth(width, of: id) }
    forgetUnusedColumns()
  }

  /// Windows sharing a column are listed together, and `full` windows each make a full column.
  init(columns: [[WindowID]], full: Set<WindowID> = []) {
    self.init()
    for members in columns where members.count > 1 {
      let id = newColumnID()
      for windowID in members { columnOf[windowID] = id }
    }
    for windowID in full { setOwnWidth(StripColumns.viewWidth, of: windowID) }
  }

  /// The columns as set, each as wide as it was made.
  func columns(of windows: [WindowID]) -> StripColumns {
    StripColumns(columnIDs: windows.map { columnOf[$0] }, widths: widths)
  }

  /// The columns as placed: each as wide as it was made, within what its windows allow.
  func columns(of windows: [TiledWindow]) -> StripColumns {
    columns(of: windows.map(\.id)).limited(to: windows)
  }

  /// The heights of the `count` rows of `windowID`'s column, sanitised as `ColumnWeights` does.
  func rowWeights(inColumnOf windowID: WindowID, count: Int) -> [Double] {
    let stored = columnOf[windowID].flatMap { rowWeights[$0] } ?? []
    return ColumnWeights(rows: [stored]).rows(inColumn: 0, count: count)
  }

  /// The columns of `windows` as set, and which one `windowID` is in.
  private func locate(
    _ windowID: WindowID, in windows: [WindowID]
  ) -> (columns: StripColumns, column: Int)? {
    let columns = columns(of: windows)
    guard let index = windows.firstIndex(of: windowID), let column = columns.column(of: index)
    else { return nil }
    return (columns, column)
  }

  /// Each column's width in thousandths of the view, left to right, as placed.
  package func widths(of windows: [TiledWindow]) -> [Int] {
    columns(of: windows).widths
  }

  /// Where `windowID` sits, its column as wide as placed.
  package func place(of windowID: WindowID, in windows: [TiledWindow]) -> ColumnPlace? {
    guard let (set, column) = locate(windowID, in: windows.map(\.id)) else { return nil }
    let columns = set.limited(to: windows)
    let members = columns.columns[column]
    return ColumnPlace(
      width: columns.widths[column],
      position: members.firstIndex { windows[$0].id == windowID } ?? 0, count: members.count)
  }

  /// One step down the ladder, over the width shown: a column wider than half turns half; a half or
  /// narrower one pulls in the next column's top window. A step its windows' limits would leave
  /// unseen isn't one: the next is taken.
  package mutating func shrink(_ windowID: WindowID, in tiled: [TiledWindow]) -> ColumnChange {
    let windows = tiled.map(\.id)
    guard let (columns, column) = locate(windowID, in: windows) else { return .notInList }
    let members = columns.columns[column]
    let shown = Shown(columns: columns, column: column, tiled: tiled)
    if shown.width > StripColumns.halfWidth, shown.changes(to: StripColumns.halfWidth) {
      if let id = columnOf[windowID] { setWidth(StripColumns.halfWidth, of: id) }
      return .changed
    }
    guard members.count < Self.maxPerColumn else { return .columnFull }
    guard columns.columns.indices.contains(column + 1) else { return .nothingToPullIn }
    let id = columnOf[windows[members[0]]] ?? newColumnID()
    for member in members { columnOf[windows[member]] = id }
    let pulled = columns.columns[column + 1][0]
    columnOf[windows[pulled]] = id
    separate(from: id, startingAt: pulled + 1, in: windows)
    forgetUnusedColumns()
    return .changed
  }

  /// Gives the run of windows holding `id` from `start` on an ID of its own. A part of the column
  /// apart from it (split by a window put inside it in another layout, or a hidden one left apart
  /// by `grow`) would otherwise join it once the window between is pulled in.
  private mutating func separate(from id: ColumnID, startingAt start: Int, in windows: [WindowID]) {
    let fresh = newColumnID()
    widths[fresh] = widths[id]
    var index = start
    while index < windows.count, columnOf[windows[index]] == id {
      columnOf[windows[index]] = fresh
      index += 1
    }
  }

  /// One step up the ladder, over the width shown: a column narrower than half turns half;
  /// otherwise it lets its bottom window out as a half column of its own, and a single window
  /// narrower than the view turns full. A step its windows' limits would leave unseen isn't one:
  /// the next is taken.
  package mutating func grow(_ windowID: WindowID, in tiled: [TiledWindow]) -> ColumnChange {
    let windows = tiled.map(\.id)
    guard let (columns, column) = locate(windowID, in: windows) else { return .notInList }
    let members = columns.columns[column]
    let shown = Shown(columns: columns, column: column, tiled: tiled)
    if shown.width < StripColumns.halfWidth, shown.changes(to: StripColumns.halfWidth) {
      resize(members, in: windows, width: StripColumns.halfWidth, heights: nil)
      return .changed
    }
    if let bottom = members.last, members.count > 1 {
      columnOf[windows[bottom]] = nil
      return .changed
    }
    guard shown.changes(to: StripColumns.viewWidth) else { return .alreadyFull }
    setOwnWidth(StripColumns.viewWidth, of: windowID)
    return .changed
  }

  /// A column's width as shown, and whether setting another would change it.
  private struct Shown {
    let width: Int
    let members: [TiledWindow]

    init(columns: StripColumns, column: Int, tiled: [TiledWindow]) {
      members = columns.columns[column].map { tiled[$0] }
      width = TiledWindow.width(columns.widths[column], allowedBy: members)
    }

    func changes(to set: Int) -> Bool {
      TiledWindow.width(set, allowedBy: members) != width
    }
  }

  /// `windowID`'s column becomes `width` wide and its rows `heights` high, as a resize left
  /// them. With a `partner`, a window of the column beside it, the divider between the two moved:
  /// the partner's column takes what this one gains or gives up, of the widths the two have on
  /// screen, both kept within `widthRange` and what their windows allow, so the two still fill what
  /// they filled.
  mutating func resize(
    columnOf windowID: WindowID, in windows: [TiledWindow], width: Int, heights: [Double],
    sharingWith partner: WindowID? = nil
  ) {
    let ids = windows.map(\.id)
    let columns = columns(of: windows)
    guard let index = ids.firstIndex(of: windowID), let column = columns.column(of: index)
    else { return }
    guard let partner, let partnerIndex = ids.firstIndex(of: partner),
      let other = columns.column(of: partnerIndex)
    else {
      resize(columns.columns[column], in: ids, width: width, heights: heights)
      return
    }
    let total = columns.widths[column] + columns.widths[other]
    let own = Self.allowedWidths(of: columns.columns[column], in: windows)
    let theirs = Self.allowedWidths(of: columns.columns[other], in: windows)
    let narrowest = max(own.lowerBound, total - theirs.upperBound)
    let widest = min(own.upperBound, total - theirs.lowerBound)
    // No share both columns' windows allow: the divider stays.
    guard narrowest <= widest else { return }
    let kept = width.clamped(to: narrowest...widest)
    resize(columns.columns[column], in: ids, width: kept, heights: heights)
    resize(columns.columns[other], in: ids, width: total - kept, heights: nil)
  }

  /// The widths a divider may give the column of `members`: within `widthRange`, and what its
  /// windows allow.
  private static func allowedWidths(
    of members: [Int], in windows: [TiledWindow]
  ) -> ClosedRange<Int> {
    let tiled = members.map { windows[$0] }
    let narrowest = TiledWindow.width(widthRange.lowerBound, allowedBy: tiled)
    let widest = TiledWindow.width(widthRange.upperBound, allowedBy: tiled)
    return narrowest...max(narrowest, widest)
  }

  /// The column of `members` becomes `width` wide, and its rows `heights` high if given. A window
  /// that is a column of its own gets an ID of its own for it.
  private mutating func resize(
    _ members: [Int], in windows: [WindowID], width: Int, heights: [Double]?
  ) {
    guard members.count > 1 else {
      setOwnWidth(width, of: windows[members[0]])
      return
    }
    let id = ownID(of: members, in: windows)
    setWidth(width, of: id)
    if let heights { rowWeights[id] = heights }
  }

  /// The ID the column of `members` holds, made its own if another column in `windows` holds it
  /// too (a hidden window coming back to a full column starts the next one with the same ID), so
  /// that resizing one leaves the other as it was.
  private mutating func ownID(of members: [Int], in windows: [WindowID]) -> ColumnID {
    let held = columnOf[windows[members[0]]]
    let isShared = windows.indices.contains { index in
      !members.contains(index) && columnOf[windows[index]] == held
    }
    if let held, !isShared { return held }
    let fresh = newColumnID()
    if let held {
      widths[fresh] = widths[held]
      rowWeights[fresh] = rowWeights[held]
    }
    for member in members { columnOf[windows[member]] = fresh }
    return fresh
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
    forgetUnusedColumns()
  }

  mutating func replace(_ old: WindowID, with new: WindowID) {
    columnOf[new] = columnOf.removeValue(forKey: old)
  }

  /// The window arrives as a column of its own, as wide as its column was.
  package mutating func adopt(_ windowID: WindowID, from other: StripLayoutState) {
    columnOf[windowID] = nil
    guard let id = other.columnOf[windowID], let width = other.widths[id] else {
      forgetUnusedColumns()
      return
    }
    setOwnWidth(width, of: windowID)
  }

  /// `windowID`, a column of its own, becomes `width` wide. It takes a fresh ID unless it is the
  /// only window holding its own, so a hidden window that shared the old one doesn't come back
  /// into a column that changed without it.
  private mutating func setOwnWidth(_ width: Int, of windowID: WindowID) {
    let held = columnOf[windowID]
    let id =
      held.flatMap { held in columnOf.values.filter { $0 == held }.count == 1 ? held : nil }
      ?? newColumnID()
    columnOf[windowID] = id
    setWidth(width, of: id)
    forgetUnusedColumns()
  }

  private mutating func setWidth(_ width: Int, of id: ColumnID) {
    let clamped = width.clamped(to: Self.widthRange)
    widths[id] = clamped == StripColumns.halfWidth ? nil : clamped
  }

  private func newColumnID() -> ColumnID {
    ColumnID((columnOf.values.max()?.value ?? 0) + 1)
  }

  private mutating func forgetUnusedColumns() {
    let used = Set(columnOf.values)
    widths = widths.filter { used.contains($0.key) }
    rowWeights = rowWeights.filter { used.contains($0.key) }
  }
}

extension StripLayoutState: Codable {
  private struct SavedColumn: Codable {
    let id: WindowID
    let column: ColumnID
  }

  private struct SavedWidth: Codable {
    let column: ColumnID
    let width: Int
  }

  private struct SavedRows: Codable {
    let column: ColumnID
    let weights: [Double]
  }

  /// How sizes were saved before the strip had columns.
  private struct SavedSize: Codable {
    let id: WindowID
    let size: String
  }

  private enum CodingKeys: String, CodingKey {
    case columns, widths, rows, full, sizes
  }

  /// The columns are a list, ordered by window, since JSON keys must be strings. A file from
  /// before free widths has the full columns' IDs; one from before columns keeps its `full`
  /// windows, and its quarter pairs come back as halves, as pairing them needs the window order.
  package init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    if let saved = try container.decodeIfPresent([SavedSize].self, forKey: .sizes) {
      self.init(columns: [], full: Set(saved.filter { $0.size == "full" }.map(\.id)))
      return
    }
    let saved = try container.decodeIfPresent([SavedColumn].self, forKey: .columns) ?? []
    let full = try container.decodeIfPresent([ColumnID].self, forKey: .full) ?? []
    let widths = try container.decodeIfPresent([SavedWidth].self, forKey: .widths) ?? []
    let rows = try container.decodeIfPresent([SavedRows].self, forKey: .rows) ?? []
    self.init(
      columnOf: Dictionary(
        saved.map { ($0.id, $0.column) }, uniquingKeysWith: { first, _ in first }),
      widths: Dictionary(
        full.map { ($0, StripColumns.viewWidth) } + widths.map { ($0.column, $0.width) },
        uniquingKeysWith: { _, last in last }),
      rowWeights: Dictionary(
        rows.map { ($0.column, $0.weights) }, uniquingKeysWith: { first, _ in first }))
  }

  package func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    let saved = columnOf.sorted { $0.key < $1.key }.map {
      SavedColumn(id: $0.key, column: $0.value)
    }
    try container.encode(saved, forKey: .columns)
    try container.encode(
      widths.sorted { $0.key < $1.key }.map { SavedWidth(column: $0.key, width: $0.value) },
      forKey: .widths)
    try container.encode(
      rowWeights.sorted { $0.key < $1.key }.map { SavedRows(column: $0.key, weights: $0.value) },
      forKey: .rows)
  }
}
