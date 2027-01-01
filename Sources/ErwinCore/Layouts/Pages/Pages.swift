/// A workspace's windows on their pages, made from the list and its shape to work out what a window
/// that comes or goes changes. No window already there ever changes its place in the list.
struct Pages: Equatable {
  private(set) var pages: [Page]

  /// `shape` has a place for each of `windows`.
  init(_ windows: [WindowID], shape: PagesShape) {
    var windows = windows.makeIterator()
    pages = shape.pages.map { page in
      Page(
        columns: page.map { column in
          Page.Column(
            width: column.width,
            rows: column.heights.compactMap { height in
              windows.next().map { Page.Row(window: $0, height: height) }
            })
        })
    }
  }

  var shape: PagesShape {
    PagesShape(
      pages: pages.map { page in
        page.columns.map {
          PagesShape.Column(width: $0.width, heights: $0.rows.map(\.height))
        }
      })
  }

  func page(of window: WindowID) -> Page? {
    pages.first { $0.windows.contains(window) }
  }

  /// Puts `window` at `index` of the list, on the page of the window before it. At the end of a
  /// full page it gets a page of its own; inside one, a column gets higher.
  mutating func insert(_ window: WindowID, at index: Int, limits: PageLimits) {
    var start = 0
    for (number, page) in pages.enumerated() {
      let count = page.windows.count
      let position = index - start
      guard position <= count else {
        start += count
        continue
      }
      let isAtAnEnd = position == 0 || position == count
      if isAtAnEnd, count >= limits.windowsPerPage {
        pages.insert(Page(window), at: position == 0 ? number : number + 1)
      } else {
        pages[number].insert(window, at: position, limits: limits)
      }
      return
    }
    pages.append(Page(window))
  }

  /// Takes `window` off its page, which goes if it was alone there. If the page is still as
  /// `opening` left it, it is again as it was before.
  mutating func remove(_ window: WindowID, undoing opening: PageOpening?, limits: PageLimits) {
    guard let number = pages.firstIndex(where: { $0.windows.contains(window) }) else { return }
    if let opening, opening.after == pages[number] {
      pages[number] = opening.before
    } else {
      pages[number].remove(window, limits: limits)
    }
    if pages[number].columns.isEmpty { pages.remove(at: number) }
  }

  mutating func limitColumns(to count: Int) {
    for number in pages.indices { pages[number].limitColumns(to: count) }
  }
}
