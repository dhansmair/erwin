/// A swipe that steps to the next or previous workspace once the fingers lift, on workspaces lying
/// one above the other: nothing follows the fingers (windows can't move vertically), so it only
/// remembers how far they went. It decides; the caller switches.
package struct WorkspaceStepSwipe: Equatable, Sendable {
  private var travel = 0.0

  package init() {}

  /// The fingers' travel since the swipe began (`SwipeUpdate`).
  package mutating func move(travel: Double) {
    self.travel = travel
  }

  /// The fingers lifted moving at `velocity`, in the travel's units a second; `distance` of
  /// travel is a whole workspace. The neighbour to switch to, or nil to stay: past
  /// half of it, or on a flick, as with the sideways swipe (see `Snap`).
  package func end(velocity: Double, distance: Double) -> ScrollDirection? {
    guard distance > 0 else { return nil }
    let point = Snap.target(
      offset: min(1, max(-1, travel / distance)), velocity: velocity / distance,
      points: [-1, 0, 1], flickVelocity: SwipeSession.flickVelocity)
    return ScrollDirection(revealedBy: point)
  }
}
