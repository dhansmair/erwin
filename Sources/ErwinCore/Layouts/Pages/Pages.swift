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

  /// Puts `window` at `index` of the list, on the page of the window before it, or on the one of
  /// the window after it if only that has one of `mates`, which it was with before. At the end of a
  /// full page it gets a page of its own; inside one, a column gets higher.
  mutating func insert(
    _ window: WindowID, at index: Int, with mates: [WindowID] = [], limits: PageLimits
  ) {
    var start = 0
    for (number, page) in pages.enumerated() {
      let count = page.windows.count
      let position = index - start
      let isPassed = position == count && belongsAfter(number, with: mates)
      guard position <= count, !isPassed else {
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

  private func belongsAfter(_ number: Int, with mates: [WindowID]) -> Bool {
    guard number + 1 < pages.count else { return false }
    return !pages[number].windows.contains(where: mates.contains)
      && pages[number + 1].windows.contains(where: mates.contains)
  }

  /// Puts `window` back as it was, at `index` of the list. Returns whether its page is still as it
  /// left it, or for a window that was alone, whether the place is between two pages.
  mutating func putBack(_ window: WindowID, at index: Int, as change: PageChange) -> Bool {
    var back = self
    if change.without.columns.isEmpty {
      let starts = [0] + shape.ranges.map(\.upperBound)
      guard let number = starts.firstIndex(of: index) else { return false }
      back.pages.insert(change.with, at: number)
    } else {
      guard let number = pages.firstIndex(of: change.without) else { return false }
      back.pages[number] = change.with
    }
    guard back.windows.firstIndex(of: window) == index else { return false }
    self = back
    return true
  }

  /// Takes `window` off its page, which goes if it was alone there. If the page is still as
  /// with `window` in `change`, it is again as without it.
  mutating func remove(_ window: WindowID, undoing change: PageChange?, limits: PageLimits) {
    guard let number = pages.firstIndex(where: { $0.windows.contains(window) }) else { return }
    if let change, change.with == pages[number] {
      pages[number] = change.without
    } else {
      pages[number].remove(window, limits: limits)
    }
    if pages[number].columns.isEmpty { pages.remove(at: number) }
  }

  /// Every page gets as many columns as `limits` allow and ask for, around the window in use.
  mutating func fit(_ limits: PageLimits, around window: WindowID?) {
    for number in pages.indices { pages[number].limitColumns(to: limits.columns) }
    tidy(around: window, limits: limits)
  }
}

/// The steps of `LayoutStep`. Each returns whether it changed anything.
extension Pages {
  mutating func take(
    _ step: LayoutStep, with window: WindowID, limits: PageLimits
  ) -> StepOutcome {
    guard let number = pages.firstIndex(where: { $0.windows.contains(window) }) else {
      return .notInList
    }
    let outcome: StepOutcome =
      switch step {
      case .grow: grow(window, on: number, limits: limits) ? .changed : .alreadyFull
      case .shrink: shrink(window, on: number, limits: limits) ? .changed : .nothingToPullIn
      case .move(let side): move(window, side, on: number, limits: limits) ? .changed : .atTheEnd
      case .swap(let side): swap(window, side, on: number, limits: limits) ? .changed : .atTheEnd
      }
    if outcome == .changed { tidy(around: window, limits: limits) }
    return outcome
  }

  private mutating func grow(_ window: WindowID, on number: Int, limits: PageLimits) -> Bool {
    switch pages[number].grow(window, limits: limits) {
    case .none: return false
    case .onThePage: break
    case .onto(let page, .left): pages.insert(page, at: number)
    case .onto(let page, .right): pages.insert(page, at: number + 1)
    }
    return true
  }

  /// While the page has a free column, the first one of the next page comes in. Then it is the
  /// next window, under the column of `window`.
  private mutating func shrink(_ window: WindowID, on number: Int, limits: PageLimits) -> Bool {
    guard let column = pages[number].place(of: window)?.column else { return false }
    let isLast = number + 1 == pages.count
    if pages[number].columns.count < limits.columns, !isLast {
      bringColumn(to: number)
      return true
    }
    if column + 1 < pages[number].columns.count {
      let isStack = pages[number].columns[column + 1].rows.count > 1
      guard isStack || pages[number].canLoseColumn(limits) || !isLast else { return false }
      let next = pages[number].takeFirst(of: column + 1)
      pages[number].put(next, in: column, atTop: false)
    } else {
      guard !isLast else { return false }
      pages[number].put(pages[number + 1].takeFirst(of: 0), in: column, atTop: false)
      removeIfEmpty(number + 1)
    }
    while number + 1 < pages.count,
      pages[number].columns.count < limits.fewestColumns(for: pages[number].windows.count)
    {
      bringColumn(to: number)
    }
    return true
  }

  private mutating func bringColumn(to number: Int) {
    pages[number].add(pages[number + 1].takeFirstColumn(), on: .right)
    removeIfEmpty(number + 1)
  }

  /// To the column or page on that side, where it lands at the height it had. Alone in its column,
  /// where joining the other would leave one stack, it changes sides with that column.
  private mutating func move(
    _ window: WindowID, _ side: Side, on number: Int, limits: PageLimits
  ) -> Bool {
    guard let column = pages[number].place(of: window)?.column else { return false }
    let beside = column + side.step
    if pages[number].columns[column].rows.count == 1, !pages[number].canLoseColumn(limits),
      pages[number].columns.indices.contains(beside)
    {
      pages[number].tradeColumns(column, beside)
      return true
    }
    let landing = Landing(of: window, on: pages)
    pages[number].shift(window, toTop: side == .left)
    guard
      pages[number].move(window, side, limits: limits)
        || leave(window, side, on: number, limits: limits)
    else { return false }
    land(window, landing)
    return true
  }

  /// Past the page's edge. Before the first page, a window out of a stack gets a column first.
  private mutating func leave(
    _ window: WindowID, _ side: Side, on number: Int, limits: PageLimits
  ) -> Bool {
    if pages.indices.contains(number + side.step) {
      cross(window, side, from: number, limits: limits)
      return true
    }
    guard pages[number].windows.count > 1 else { return false }
    if side == .left, pages[number].clearFirstColumn() { return true }
    pages[number].remove(window, limits: limits)
    pages.insert(Page(window), at: side == .left ? number : number + 1)
    return true
  }

  /// Onto the page beside, at the edge it came over.
  private mutating func cross(
    _ window: WindowID, _ side: Side, from number: Int, limits: PageLimits
  ) {
    let other = number + side.step
    pages[number].remove(window, limits: limits)
    if pages[other].columns.count < limits.columns {
      pages[other].add(
        Page.Column(width: 1, rows: [Page.Row(window: window, height: 1)]), on: side.opposite)
    } else {
      let edge = side == .right ? 0 : pages[other].columns.count - 1
      pages[other].put(window, in: edge, atTop: side == .right)
    }
    removeIfEmpty(number)
  }

  private mutating func land(_ window: WindowID, _ landing: Landing) {
    for number in pages.indices {
      guard let column = pages[number].place(of: window)?.column else { continue }
      var windows = pages[number].columns[column].rows.map(\.window).filter { $0 != window }
      windows.insert(window, at: landing.place(among: windows))
      pages[number].arrange(windows, in: column)
    }
  }

  /// With its neighbour in the list, on the same page. Past the page's edge that would send the
  /// other window back, so there it goes over alone.
  private mutating func swap(
    _ window: WindowID, _ side: Side, on number: Int, limits: PageLimits
  ) -> Bool {
    let windows = pages[number].windows
    guard let index = windows.firstIndex(of: window) else { return false }
    if windows.indices.contains(index + side.step) {
      pages[number].trade(window, windows[index + side.step])
      return true
    }
    guard pages.indices.contains(number + side.step) else { return false }
    cross(window, side, from: number, limits: limits)
    return true
  }

  private mutating func removeIfEmpty(_ number: Int) {
    if pages[number].columns.isEmpty { pages.remove(at: number) }
  }

  /// Every page has enough columns again.
  private mutating func tidy(around window: WindowID?, limits: PageLimits) {
    let inUse = window.flatMap { window in pages.firstIndex { $0.windows.contains(window) } } ?? 0
    for number in pages.indices { pages[number].open(atBottom: number < inUse, limits: limits) }
  }

  var windows: [WindowID] { pages.flatMap(\.windows) }
}
