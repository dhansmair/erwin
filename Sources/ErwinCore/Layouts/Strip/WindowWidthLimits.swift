import CoreGraphics

/// The width limits learned for a workspace's windows. Not saved: an erwind that starts learns
/// them again at a window's first placement.
package struct WindowWidthLimits: Equatable, Sendable {
  private var limits: [WindowID: WidthLimits] = [:]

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
    let old = limits(of: windowID)
    let learned = old.learning(asked: asked, landed: landed, in: area, gaps: gaps)
    guard learned != old else { return false }
    limits[windowID] = learned
    return true
  }

  mutating func forget(_ windowID: WindowID) {
    limits[windowID] = nil
  }

  mutating func replace(_ old: WindowID, with new: WindowID) {
    limits[new] = limits.removeValue(forKey: old)
  }

  /// `windowID` arrives with the limits learned on `other`.
  mutating func adopt(_ windowID: WindowID, from other: WindowWidthLimits) {
    limits[windowID] = other.limits[windowID]
  }
}
