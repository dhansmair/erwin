/// The shape of the pages, which has a place for every tiled window of the list, in whatever
/// layout the workspace is.
package struct PagesLayoutState: LayoutState {
  private(set) var shape = PagesShape()
  package private(set) var limits = PageLimits()
  /// For each tiled window that came to a page with others, and each one that left its slot and may
  /// be back.
  private var changes: [WindowID: PageChange] = [:]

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
    changes = [:]
    for count in windows.indices { join(windows[count], in: Array(windows[...count])) }
  }

  package mutating func join(_ windowID: WindowID, in windows: [WindowID]) {
    guard let index = windows.firstIndex(of: windowID) else { return }
    let others = windows.filter { $0 != windowID }
    let before = Pages(others, shape: shape(for: others))
    let change = changes.removeValue(forKey: windowID)
    var after = before
    if change.map({ after.putBack(windowID, at: index, as: $0) }) != true {
      after.insert(windowID, at: index, with: change?.without.windows ?? [], limits: limits)
    }
    shape = after.shape
    guard let page = after.page(of: windowID),
      let old = page.windows.first(where: { $0 != windowID }).flatMap(before.page)
    else { return }
    changes[windowID] = PageChange(without: old, with: page)
  }

  package mutating func leave(_ windowID: WindowID, from windows: [WindowID]) {
    var pages = Pages(windows, shape: shape(for: windows))
    guard let page = pages.page(of: windowID) else { return }
    pages.remove(windowID, undoing: changes[windowID], limits: limits)
    shape = pages.shape
    let rest = page.windows.first { $0 != windowID }.flatMap(pages.page)
    changes[windowID] = PageChange(without: rest ?? Page(columns: []), with: page)
  }

  /// The window closed, or comes back as a new one would.
  mutating func forget(_ windowID: WindowID) {
    changes[windowID] = nil
  }

  mutating func forgetAll(except windowIDs: Set<WindowID>) {
    changes = changes.filter { windowIDs.contains($0.key) }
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
    changes = [:]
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
    if let change = changes.removeValue(forKey: old) { changes[new] = change }
    changes = changes.mapValues { $0.replacing(old, with: new) }
  }
}

extension PagesLayoutState: Codable {
  /// The names in state files, from when only opening a window was kept.
  private struct SavedChange: Codable {
    let id: WindowID
    let opening: PageChange
  }

  private enum CodingKeys: String, CodingKey {
    case shape, limits
    case changes = "openings"
  }

  package init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    shape = try container.decode(PagesShape.self, forKey: .shape)
    limits = try container.decode(PageLimits.self, forKey: .limits)
    changes = Dictionary(
      try container.decode([SavedChange].self, forKey: .changes).map { ($0.id, $0.opening) },
      uniquingKeysWith: { first, _ in first })
  }

  /// The changes are a list, ordered by window, since JSON keys must be strings.
  package func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(shape, forKey: .shape)
    try container.encode(limits, forKey: .limits)
    try container.encode(
      changes.sorted { $0.key < $1.key }.map { SavedChange(id: $0.key, opening: $0.value) },
      forKey: .changes)
  }
}
