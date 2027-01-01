/// How many windows a page of the `pages` layout takes: the same for every workspace, from the
/// config.
package struct PageLimits: Codable, Equatable, Sendable {
  /// A page with as many windows has at least this many columns, never one stack.
  static let fewestColumns = 2

  /// How many windows that open stack up in a column before the next column takes one.
  package let rows: Int
  package let columns: Int

  package init(rows: Int = 2, columns: Int = 2) {
    self.rows = max(1, rows)
    self.columns = max(1, columns)
  }

  var windowsPerPage: Int { rows * columns }

  func fewestColumns(for count: Int) -> Int {
    min(Self.fewestColumns, columns, count)
  }
}
