import CoreGraphics

/// How a workspace's windows move from one arrangement to another, in any layout: a retile, or
/// the strip's view scrolling. Worked out up front from where every window is before and after,
/// so a transition or a trackpad swipe can run it forwards, part-way, or back. Windows out of
/// view at both ends stay parked and take no part.
package struct ScrollPlan: Equatable, Sendable {
  /// Where the windows coming into view wait before they slide: resized for the view, off screen.
  package private(set) var start: [Placement] = []
  package private(set) var tracks: [Track] = []
  /// Where every window taking part ends up: in its slot, or parked if it left the view.
  package private(set) var finals: [Placement] = []
  /// Where every window taking part goes back to if the scroll is called off.
  package private(set) var returns: [Placement] = []
  /// Each track's window size where it keeps one: the size it has where it is in view.
  private var sizes: [CGSize] = []

  /// `before` and `after` are the workspace's `arrangement` before and after a change. Each
  /// window slides from one frame to the other, kept where macOS accepts a position, so a window
  /// leaving or entering on the left waits at the edge instead of going further. One in view at
  /// both ends changes its size along the way.
  package init(from before: [Placement], to after: [Placement], on display: DisplayInfo) {
    let old = Dictionary(before.map { ($0.id, $0.frame) }, uniquingKeysWith: { first, _ in first })
    for placement in after {
      guard let previous = old[placement.id], previous != placement.frame else { continue }
      let target = placement.frame
      let wasShown = display.shows(previous)
      let isShown = display.shows(target)
      guard wasShown || isShown else { continue }
      let resizes = wasShown && isShown && Self.isResize(from: previous.size, to: target.size)
      let track =
        Self.jumpingTrack(placement.id, from: previous, to: target, on: display)
        ?? Track(
          id: placement.id, start: previous.origin, end: target.origin,
          allowedX: Parking.allowedX(width: target.width, on: display),
          sizes: resizes ? Track.Sizes(start: previous.size, end: target.size) : nil)
      tracks.append(track)
      if !wasShown {
        // Coming in from the right, this is where the window is parked already.
        start.append(
          Placement(
            id: placement.id, frame: CGRect(origin: track.position(at: 0), size: target.size)))
      }
      sizes.append(isShown ? target.size : previous.size)
      finals.append(
        isShown
          ? placement
          : Placement(id: placement.id, frame: Parking.frame(for: previous, on: display)))
      returns.append(
        Placement(
          id: placement.id, frame: wasShown ? previous : Parking.frame(for: previous, on: display)))
    }
  }

  /// The way of a window leaving the view through an edge with a neighbouring display, or coming
  /// in through one: it moves with the others as far as `NeighbourEdge` lets it reach past that
  /// edge and jumps to where it is parked there, or waits parked and jumps in there; nil for a
  /// window whose way doesn't reach that far. Going on toward the other display, macOS would
  /// pull it back or hand it over to that display.
  private static func jumpingTrack(
    _ id: WindowID, from previous: CGRect, to target: CGRect, on display: DisplayInfo
  ) -> Track? {
    let allowed = Parking.allowedX(width: previous.width, on: display)
    func edge(beyond position: CGFloat) -> CGFloat? {
      if display.neighbours.contains(.left), position < allowed.lowerBound {
        return allowed.lowerBound
      }
      if display.neighbours.contains(.right), position > allowed.upperBound {
        return allowed.upperBound
      }
      return nil
    }
    let parked = Parking.frame(for: previous, on: display)
    let leaving = edge(beyond: target.minX)
    guard let edgeX = leaving ?? edge(beyond: previous.minX), target.minX != previous.minX
    else { return nil }
    let share = Double((edgeX - previous.minX) / (target.minX - previous.minX)).clamped(to: 0...1)
    if leaving != nil {
      let exit = CGRect(origin: CGPoint(x: edgeX, y: previous.minY), size: previous.size)
      return Track(
        id: id, start: previous.origin, end: parked.origin,
        jump: Track.Jump(exit: exit, entry: parked, share: share))
    }
    let entry = CGRect(origin: CGPoint(x: edgeX, y: target.minY), size: target.size)
    return Track(
      id: id, start: parked.origin, end: target.origin,
      jump: Track.Jump(exit: parked, entry: entry, share: share))
  }

  /// Slots that round differently differ by a point (the strip's half columns between the two
  /// halves of the view, the rows of a stack): a window going from one to the other keeps its
  /// size on the way and takes the new one at the end.
  private static func isResize(from start: CGSize, to end: CGSize) -> Bool {
    abs(start.width - end.width) > 1 || abs(start.height - end.height) > 1
  }

  /// The windows taking part.
  package var windows: Set<WindowID> {
    Set(tracks.map(\.id))
  }

  /// Where the windows taking part are `progress` of the way along, following the fingers
  /// exactly.
  package func placements(at progress: Double) -> [Placement] {
    zip(tracks, sizes).map { track, size in
      Placement(
        id: track.id,
        frame: CGRect(
          origin: track.position(at: progress, easing: Easing.linear),
          size: track.size(at: progress, easing: Easing.linear) ?? size))
    }
  }
}
