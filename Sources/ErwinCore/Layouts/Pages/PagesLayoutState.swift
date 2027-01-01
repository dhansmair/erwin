/// The shape of the pages, which has a place for every tiled window of the list, in whatever
/// layout the workspace is.
package struct PagesLayoutState: LayoutState {
  private(set) var shape = PagesShape()
  package private(set) var limits = PageLimits()
  /// What each tiled window changed on its page when it opened, unless it opened the page.
  private var openings: [WindowID: PageOpening] = [:]

  package init() {}

  /// The shape, or for a list it has no places for (one saved before `pages` existed), the one
  /// its windows get opened one after the other.
  func shape(for windows: [WindowID]) -> PagesShape {
    guard shape.count != windows.count else { return shape }
    var filled = self
    filled.begin(with: windows)
    return filled.shape
  }

  /// The windows fill pages as if opened one after the other.
  package mutating func begin(with windows: [WindowID]) {
    shape = PagesShape()
    openings = [:]
    for count in windows.indices { join(windows[count], in: Array(windows[...count])) }
  }

  package mutating func join(_ windowID: WindowID, in windows: [WindowID]) {
    guard let index = windows.firstIndex(of: windowID) else { return }
    let others = windows.filter { $0 != windowID }
    let before = Pages(others, shape: shape(for: others))
    var after = before
    after.insert(windowID, at: index, limits: limits)
    shape = after.shape
    guard let opened = after.page(of: windowID),
      let old = opened.windows.first(where: { $0 != windowID }).flatMap(before.page)
    else { return }
    openings[windowID] = PageOpening(before: old, after: opened)
  }

  package mutating func leave(_ windowID: WindowID, from windows: [WindowID]) {
    var pages = Pages(windows, shape: shape(for: windows))
    pages.remove(windowID, undoing: openings.removeValue(forKey: windowID), limits: limits)
    shape = pages.shape
  }

  /// At the end of a full page, so the window gets a page of its own after it.
  func openingIndex(at index: Int, in windows: [WindowID]) -> Int {
    guard let range = shape(for: windows).ranges.first(where: { $0.contains(index - 1) }),
      range.count >= limits.windowsPerPage
    else { return index }
    return range.upperBound
  }

  /// The pages follow new limits, and what windows changed under the old ones is forgotten, as it
  /// could bring back a page that isn't allowed any more. A list without places gets them.
  package mutating func setLimits(
    _ limits: PageLimits, for windows: [WindowID], around focused: WindowID? = nil
  ) {
    guard shape.count == windows.count else {
      self.limits = limits
      return begin(with: windows)
    }
    guard limits != self.limits else { return }
    var pages = Pages(windows, shape: shape(for: windows))
    pages.fit(limits, around: focused)
    shape = pages.shape
    openings = [:]
    self.limits = limits
  }

  /// `windows` comes back in its new order.
  mutating func take(
    _ step: LayoutStep, with window: WindowID, in windows: inout [WindowID]
  ) -> StepOutcome {
    var pages = Pages(windows, shape: shape(for: windows))
    let outcome = pages.take(step, with: window, limits: limits)
    guard outcome == .changed else { return outcome }
    shape = pages.shape
    windows = pages.windows
    return .changed
  }

  /// The places of an earlier step, for as many windows.
  mutating func restore(_ shape: PagesShape) {
    self.shape = shape
  }

  /// The places in the list of the column on that side, on the next page past a page's edge.
  func column(_ side: Side, of index: Int, in windows: [WindowID]) -> Range<Int>? {
    var columns: [Range<Int>] = []
    for column in shape(for: windows).pages.joined() {
      let start = columns.last?.upperBound ?? 0
      columns.append(start..<start + column.heights.count)
    }
    guard let own = columns.firstIndex(where: { $0.contains(index) }),
      columns.indices.contains(own + side.step)
    else { return nil }
    return columns[own + side.step]
  }

  mutating func resize(page: Int, to weights: ColumnWeights, for windows: [WindowID]) {
    shape = shape(for: windows)
    shape.resize(page: page, to: weights)
  }

  mutating func replace(_ old: WindowID, with new: WindowID) {
    openings[new] = openings.removeValue(forKey: old)
    openings = openings.mapValues { $0.replacing(old, with: new) }
  }
}

extension PagesLayoutState: Codable {
  private struct SavedOpening: Codable {
    let id: WindowID
    let opening: PageOpening
  }

  private enum CodingKeys: String, CodingKey {
    case shape, limits, openings
  }

  package init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    shape = try container.decode(PagesShape.self, forKey: .shape)
    limits = try container.decode(PageLimits.self, forKey: .limits)
    openings = Dictionary(
      try container.decode([SavedOpening].self, forKey: .openings).map { ($0.id, $0.opening) },
      uniquingKeysWith: { first, _ in first })
  }

  /// The openings are a list, ordered by window, since JSON keys must be strings.
  package func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(shape, forKey: .shape)
    try container.encode(limits, forKey: .limits)
    try container.encode(
      openings.sorted { $0.key < $1.key }.map { SavedOpening(id: $0.key, opening: $0.value) },
      forKey: .openings)
  }
}
