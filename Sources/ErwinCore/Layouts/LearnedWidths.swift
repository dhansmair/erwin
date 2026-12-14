import CoreGraphics

/// What was learned of the widths a workspace's windows allow. Not saved: an erwind that starts
/// learns them again at a window's first placement.
package struct LearnedWidths: Equatable, Sendable {
  /// A window's limits are in thousandths of the area they were learned on, so they hold only on an
  /// area of that width: a workspace moved to a display of another width learns them anew.
  private struct Learned: Equatable, Sendable {
    var window: TiledWindow
    var areaWidth: CGFloat
  }

  private var windows: [WindowID: Learned] = [:]
  /// Windows whose app reported a size it then didn't keep: learning from them again would only
  /// repeat the mistake, a retile each time.
  private var distrusted: Set<WindowID> = []

  package init() {}

  package func window(_ windowID: WindowID) -> TiledWindow {
    windows[windowID]?.window ?? TiledWindow(windowID)
  }

  /// Learns from a placement of `windowID` (see `TiledWindow.learningWidth`). Returns whether
  /// what is known of it changed.
  mutating func learn(
    _ windowID: WindowID, asked: CGRect, landed: CGRect, in area: CGRect, gaps: LayoutGaps
  ) -> Bool {
    guard !distrusted.contains(windowID) else { return false }
    let old = window(windowID)
    let known = windows[windowID]?.areaWidth == area.width ? old : TiledWindow(windowID)
    let learned = known.learningWidth(asked: asked, landed: landed, in: area, gaps: gaps)
    guard learned != old else { return false }
    windows[windowID] = Learned(window: learned, areaWidth: area.width)
    return true
  }

  /// Whether `frame`, reported on `area`, is outside the widths `windowID` was seen to allow there.
  func isContradicted(
    _ windowID: WindowID, by frame: CGRect, in area: CGRect, gaps: LayoutGaps
  ) -> Bool {
    guard let learned = windows[windowID], learned.areaWidth == area.width else { return false }
    return learned.window.isWidthContradicted(by: frame, in: area, gaps: gaps)
  }

  /// The window is asked for its column's width again, and learned from anew.
  mutating func reset(_ windowID: WindowID) {
    windows[windowID] = nil
  }

  mutating func distrust(_ windowID: WindowID) {
    windows[windowID] = nil
    distrusted.insert(windowID)
  }

  /// Also trusts the window again: one that comes back is learned from anew.
  mutating func forget(_ windowID: WindowID) {
    windows[windowID] = nil
    distrusted.remove(windowID)
  }

  mutating func replace(_ old: WindowID, with new: WindowID) {
    windows[new] = windows.removeValue(forKey: old).map {
      Learned(
        window: TiledWindow(new, minWidth: $0.window.minWidth, maxWidth: $0.window.maxWidth),
        areaWidth: $0.areaWidth)
    }
    if distrusted.remove(old) != nil { distrusted.insert(new) }
  }

  /// `windowID` arrives with what was learned of it on `other`.
  mutating func adopt(_ windowID: WindowID, from other: LearnedWidths) {
    windows[windowID] = other.windows[windowID]
    if other.distrusted.contains(windowID) { distrusted.insert(windowID) }
  }
}
