/// Where a list of windows breaks into pages, columns and rows, and the size of each place. It
/// names no window: the list says which one is in which place.
package struct PagesShape: Codable, Equatable, Sendable {
  struct Column: Codable, Equatable, Sendable {
    /// A share of the page's width, next to the other columns' shares.
    var width: Double
    /// Top to bottom, a share of the column's height each.
    var heights: [Double]
  }

  typealias Page = [Column]

  private(set) var pages: [Page]

  init(pages: [Page] = []) {
    self.pages = pages
  }

  /// Sizes from a file that can't share out space are made equal, and empty places dropped.
  package init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    pages = try container.decode([Page].self, forKey: .pages).map { page in
      let columns = page.filter { !$0.heights.isEmpty }
      let weights = ColumnWeights(columns: columns.map(\.width), rows: columns.map(\.heights))
      return zip(weights.columns, weights.rows).map { Column(width: $0, heights: $1) }
    }.filter { !$0.isEmpty }
  }

  /// How many windows have a place.
  var count: Int {
    pages.reduce(0) { $0 + Self.count(of: $1) }
  }

  static func count(of page: Page) -> Int {
    page.reduce(0) { $0 + $1.heights.count }
  }

  /// The windows of each page, by index in the list.
  var ranges: [Range<Int>] {
    var start = 0
    return pages.map { page in
      defer { start += Self.count(of: page) }
      return start..<(start + Self.count(of: page))
    }
  }

  func page(of index: Int) -> Int? {
    ranges.firstIndex { $0.contains(index) }
  }

  /// The places stay and take these sizes.
  mutating func resize(page: Int, to weights: ColumnWeights) {
    let widths = weights.columns(count: pages[page].count)
    for column in pages[page].indices {
      pages[page][column] = Column(
        width: widths[column],
        heights: weights.rows(inColumn: column, count: pages[page][column].heights.count))
    }
  }
}
