/// How many windows a page of the `pages` layout takes, and in how many columns: the same for every
/// workspace, from the config.
package struct PageLimits: Equatable, Sendable {
  /// How many windows that open stack up in a column before the next column takes one.
  package let rows: Int
  /// The most columns a page has.
  package let columns: Int
  /// The fewest columns of a page with as many windows; `columns` comes first.
  package let minColumns: Int

  package init(rows: Int = 2, columns: Int = 2, minColumns: Int = 2) {
    self.rows = max(1, rows)
    self.columns = max(1, columns)
    self.minColumns = max(1, minColumns)
  }

  var windowsPerPage: Int { rows * columns }

  func fewestColumns(for count: Int) -> Int {
    min(minColumns, columns, count)
  }
}

extension PageLimits: Codable {
  /// A file from before `minColumns` was a setting has none: it was 2.
  package init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      rows: try container.decode(Int.self, forKey: .rows),
      columns: try container.decode(Int.self, forKey: .columns),
      minColumns: try container.decodeIfPresent(Int.self, forKey: .minColumns) ?? 2)
  }
}
