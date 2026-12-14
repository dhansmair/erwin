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
  package var float: FloatLayoutState
  package private(set) var widthLimits = WindowWidthLimits()

  private enum CodingKeys: String, CodingKey {
    case tall, grid, full, hstack, vstack, strip, float
  }

  package init(
    tall: TallLayoutState = .init(), grid: GridLayoutState = .init(),
    full: FullLayoutState = .init(), hstack: StackLayoutState = .init(),
    vstack: StackLayoutState = .init(), strip: StripLayoutState = .init(),
    float: FloatLayoutState = .init()
  ) {
    self.tall = tall
    self.grid = grid
    self.full = full
    self.hstack = hstack
    self.vstack = vstack
    self.strip = strip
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
    float = try container.decodeIfPresent(FloatLayoutState.self, forKey: .float) ?? .init()
  }

  /// `windows` is the list the window leaves, still holding it.
  mutating func remove(_ windowID: WindowID, from windows: [WindowID]) {
    tall.remove(windowID, from: windows)
    grid.remove(windowID, from: windows)
    full.remove(windowID, from: windows)
    hstack.remove(windowID, from: windows)
    vstack.remove(windowID, from: windows)
    strip.remove(windowID, from: windows)
    widthLimits.forget(windowID)
  }

  /// Only the strip keeps state per window; the others keep it by place in the list.
  mutating func replace(_ old: WindowID, with new: WindowID) {
    strip.replace(old, with: new)
    widthLimits.replace(old, with: new)
  }

  mutating func swap(_ first: WindowID, _ second: WindowID) {
    tall.swap(first, second)
    grid.swap(first, second)
    full.swap(first, second)
    hstack.swap(first, second)
    vstack.swap(first, second)
    strip.swap(first, second)
  }

  mutating func adopt(_ windowID: WindowID, from other: LayoutStates) {
    tall.adopt(windowID, from: other.tall)
    grid.adopt(windowID, from: other.grid)
    full.adopt(windowID, from: other.full)
    hstack.adopt(windowID, from: other.hstack)
    vstack.adopt(windowID, from: other.vstack)
    strip.adopt(windowID, from: other.strip)
    widthLimits.adopt(windowID, from: other.widthLimits)
  }

  /// A column the user made wider or narrower asks its windows for the new width again: a limit
  /// learned from a wrong report, or one the app has since changed, gives way.
  mutating func forgetWidthLimits(
    ofColumnsResizedSince old: StripLayoutState, in windows: [WindowID]
  ) {
    guard strip != old else { return }
    for windowID in windows
    where old.place(of: windowID, in: windows)?.width
      != strip.place(of: windowID, in: windows)?.width
    {
      widthLimits.reset(windowID)
    }
  }

  /// Whether `frame`, reported for `windowID` on `area`, is outside the widths it was seen to
  /// allow.
  package func widthLimits(
    of windowID: WindowID, areContradictedBy frame: CGRect, in area: CGRect, gaps: LayoutGaps
  ) -> Bool {
    widthLimits.limits(of: windowID).isContradicted(by: frame, in: area, gaps: gaps)
  }

  /// Drops the limits a report contradicted, and learns no more for the window: its app reported
  /// a size it hadn't taken.
  package mutating func distrustWidthLimits(of windowID: WindowID) {
    widthLimits.distrust(windowID)
  }

  /// Learns from a placement of `windowID` on `area` the widths it allows. Returns whether they
  /// changed.
  package mutating func learnWidth(
    of windowID: WindowID, asked: CGRect, landed: CGRect, in area: CGRect, gaps: LayoutGaps
  ) -> Bool {
    widthLimits.learn(windowID, asked: asked, landed: landed, in: area, gaps: gaps)
  }
}
