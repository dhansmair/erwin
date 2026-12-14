import CoreGraphics

/// The width limits learned for a workspace's windows. Not saved: an erwind that starts learns
/// them again at a window's first placement.
package struct WindowWidthLimits: Equatable, Sendable {
  private var limits: [WindowID: WidthLimits] = [:]
  /// Windows whose app reported a size it then didn't keep: learning from them again would only
  /// repeat the mistake, a retile each time.
  private var distrusted: Set<WindowID> = []

  package init(_ limits: [WindowID: WidthLimits] = [:]) {
    self.limits = limits
  }

  package func limits(of windowID: WindowID) -> WidthLimits {
    limits[windowID] ?? WidthLimits()
  }

  /// Learns from a placement of `windowID` (see `WidthLimits.learning`). Returns whether its
  /// limits changed.
  mutating func learn(
    _ windowID: WindowID, asked: CGRect, landed: CGRect, in area: CGRect, gaps: LayoutGaps
  ) -> Bool {
    guard !distrusted.contains(windowID) else { return false }
    let old = limits(of: windowID)
    let learned = old.learning(asked: asked, landed: landed, in: area, gaps: gaps)
    guard learned != old else { return false }
    limits[windowID] = learned
    return true
  }

  /// The window is asked for its column's width again, and learned from anew.
  mutating func reset(_ windowID: WindowID) {
    limits[windowID] = nil
  }

  mutating func distrust(_ windowID: WindowID) {
    limits[windowID] = nil
    distrusted.insert(windowID)
  }

  /// The window left the workspace.
  mutating func forget(_ windowID: WindowID) {
    limits[windowID] = nil
    distrusted.remove(windowID)
  }

  mutating func replace(_ old: WindowID, with new: WindowID) {
    limits[new] = limits.removeValue(forKey: old)
    if distrusted.remove(old) != nil { distrusted.insert(new) }
  }

  /// `windowID` arrives with what was learned of it on `other`.
  mutating func adopt(_ windowID: WindowID, from other: WindowWidthLimits) {
    limits[windowID] = other.limits[windowID]
    if other.distrusted.contains(windowID) { distrusted.insert(windowID) }
  }
}
