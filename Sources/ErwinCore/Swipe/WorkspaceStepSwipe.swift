/// A swipe up or down that steps to the next or previous workspace once the fingers lift, on
/// workspaces lying one above the other: nothing follows the fingers (windows can't move
/// vertically), so it only remembers how far they went. Fingers up bring in the next workspace
/// (below), fingers down the previous one. It decides; the caller switches.
package struct WorkspaceStepSwipe: Equatable, Sendable {
  private var travel = 0.0

  package init() {}

  /// The fingers have gone `travel` up (negative is down) since the swipe began, in trackpad
  /// heights.
  package mutating func move(travel: Double) {
    self.travel = travel
  }

  /// The fingers lifted moving at `velocity` trackpad heights a second, up being positive;
  /// `distance` of travel is a whole workspace. The neighbour to switch to, or nil to stay: past
  /// half of it, or on a flick, as with the sideways swipe (see `Snap`).
  package func end(velocity: Double, distance: Double) -> ScrollDirection? {
    guard distance > 0 else { return nil }
    let point = Snap.target(
      offset: min(1, max(-1, -travel / distance)), velocity: -velocity / distance,
      points: [-1, 0, 1], flickVelocity: SwipeSession.flickVelocity)
    return ScrollDirection(revealedBy: point)
  }
}
