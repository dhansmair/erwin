import CoreGraphics

/// Holds every layout's state, not only the active one's, so a layout's state survives switching
/// away and back, and the widths each window was seen to allow, which every layout is given.
package struct LayoutStates: Codable, Equatable, Sendable {
  package var tall: TallLayoutState
  package var grid: GridLayoutState
  package var full: FullLayoutState
  package var hstack: StackLayoutState
  package var vstack: StackLayoutState
  package var strip: StripLayoutState
  package var pages: PagesLayoutState
  package var float: FloatLayoutState
  private var learnedWidths = LearnedWidths()

  private enum CodingKeys: String, CodingKey {
    case tall, grid, full, hstack, vstack, strip, pages, float
  }

  package init(
    tall: TallLayoutState = .init(), grid: GridLayoutState = .init(),
    full: FullLayoutState = .init(), hstack: StackLayoutState = .init(),
    vstack: StackLayoutState = .init(), strip: StripLayoutState = .init(),
    pages: PagesLayoutState = .init(), float: FloatLayoutState = .init()
  ) {
    self.tall = tall
    self.grid = grid
    self.full = full
    self.hstack = hstack
    self.vstack = vstack
    self.strip = strip
    self.pages = pages
    self.float = float
  }

  /// A layout missing from the file, as in one written before that layout existed, gets a new
  /// workspace's state.
  package init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    tall = try container.decodeIfPresent(TallLayoutState.self, forKey: .tall) ?? .init()
    grid = try container.decodeIfPresent(GridLayoutState.self, forKey: .grid) ?? .init()
    full = try container.decodeIfPresent(FullLayoutState.self, forKey: .full) ?? .init()
    hstack = try container.decodeIfPresent(StackLayoutState.self, forKey: .hstack) ?? .init()
    vstack = try container.decodeIfPresent(StackLayoutState.self, forKey: .vstack) ?? .init()
    strip = try container.decodeIfPresent(StripLayoutState.self, forKey: .strip) ?? .init()
    pages = try container.decodeIfPresent(PagesLayoutState.self, forKey: .pages) ?? .init()
    float = try container.decodeIfPresent(FloatLayoutState.self, forKey: .float) ?? .init()
  }

  /// `windows` is the list the window is in now.
  mutating func join(_ windowID: WindowID, in windows: [WindowID]) {
    tall.join(windowID, in: windows)
    grid.join(windowID, in: windows)
    full.join(windowID, in: windows)
    hstack.join(windowID, in: windows)
    vstack.join(windowID, in: windows)
    strip.join(windowID, in: windows)
    pages.join(windowID, in: windows)
  }

  /// `windows` is the list the window gives up its slot in, still holding it.
  mutating func leave(_ windowID: WindowID, from windows: [WindowID]) {
    tall.leave(windowID, from: windows)
    grid.leave(windowID, from: windows)
    full.leave(windowID, from: windows)
    hstack.leave(windowID, from: windows)
    vstack.leave(windowID, from: windows)
    strip.leave(windowID, from: windows)
    pages.leave(windowID, from: windows)
  }

  /// `windows` is the list the window leaves, still holding it.
  mutating func remove(_ windowID: WindowID, from windows: [WindowID]) {
    tall.remove(windowID, from: windows)
    grid.remove(windowID, from: windows)
    full.remove(windowID, from: windows)
    hstack.remove(windowID, from: windows)
    vstack.remove(windowID, from: windows)
    strip.remove(windowID, from: windows)
    pages.remove(windowID, from: windows)
    learnedWidths.forget(windowID)
  }

  /// `windowID`, without a slot here, closed, or comes back as a new window would.
  mutating func forgetPlace(of windowID: WindowID) {
    pages.forget(windowID)
  }

  /// Forgets where any other window was.
  mutating func keepPlaces(of windowIDs: Set<WindowID>) {
    pages.forgetAll(except: windowIDs)
  }

  /// A tab group elsewhere shows another tab: the place its window left here is `new`'s.
  mutating func replaceAway(_ old: WindowID, with new: WindowID) {
    pages.replace(old, with: new)
  }

  /// Only the strip and the pages name windows; the others keep their state by place in the list.
  mutating func replace(_ old: WindowID, with new: WindowID) {
    strip.replace(old, with: new)
    pages.replace(old, with: new)
    learnedWidths.replace(old, with: new)
  }

  mutating func swap(_ first: WindowID, _ second: WindowID) {
    tall.swap(first, second)
    grid.swap(first, second)
    full.swap(first, second)
    hstack.swap(first, second)
    vstack.swap(first, second)
    strip.swap(first, second)
    pages.swap(first, second)
  }

  mutating func adopt(_ windowID: WindowID, from other: LayoutStates) {
    tall.adopt(windowID, from: other.tall)
    grid.adopt(windowID, from: other.grid)
    full.adopt(windowID, from: other.full)
    hstack.adopt(windowID, from: other.hstack)
    vstack.adopt(windowID, from: other.vstack)
    strip.adopt(windowID, from: other.strip)
    pages.adopt(windowID, from: other.pages)
    learnedWidths.adopt(windowID, from: other.learnedWidths)
  }

  package func isWidthContradicted(
    of windowID: WindowID, by frame: CGRect, in area: CGRect, gaps: LayoutGaps
  ) -> Bool {
    learnedWidths.isContradicted(windowID, by: frame, in: area, gaps: gaps)
  }

  /// Drops the limits a report contradicted, and learns no more for the window: its app reported
  /// a size it hadn't taken.
  package mutating func distrustWidthLimits(of windowID: WindowID) {
    learnedWidths.distrust(windowID)
  }

  /// `windowIDs` with the widths each was seen to allow: what the layouts place.
  package func tiledWindows(_ windowIDs: [WindowID]) -> [TiledWindow] {
    windowIDs.map(learnedWidths.window)
  }

  /// Learns from a placement of `windowID` on `area` the widths it allows. Returns whether they
  /// changed.
  package mutating func learnWidth(
    of windowID: WindowID, asked: CGRect, landed: CGRect, in area: CGRect, gaps: LayoutGaps
  ) -> Bool {
    learnedWidths.learn(windowID, asked: asked, landed: landed, in: area, gaps: gaps)
  }
}
