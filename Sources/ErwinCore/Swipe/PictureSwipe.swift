/// A trackpad swipe along the row of workspaces shown with pictures (`slides.mode = "pictures"`):
/// a panel covers the display with the current workspace's pictures, which follow the fingers,
/// and the windows only move under it. When a side first shows, its windows go to their slots
/// (a parked window's picture is blank) and the current ones park, the plan's `finals`; turning
/// back puts them back, its `returns`. On release the pictures settle on the neighbour or back,
/// as `Snap` decides for the windows' swipe. It decides; the caller places the windows and drives
/// the panel.
package struct PictureSwipe: Equatable, Sendable {
  /// The switch to one neighbour: how its windows move, and its pictures.
  package struct Side: Equatable, Sendable {
    package let plan: SlidePlan
    package var pictures: PictureSlide

    package init(plan: SlidePlan, pictures: PictureSlide) {
      self.plan = plan
      self.pictures = pictures
    }
  }

  /// What one position of the fingers asks for.
  package struct Step: Equatable, Sendable {
    /// Placed under the panel first: a side's windows coming out, or going back.
    package var placements: [Placement] = []
    /// The side newly shown, whose entering pictures the panel takes.
    package var revealed: PictureSlide?
    /// How far along the shown side's motions the pictures are, 0 to 1.
    package var progress = 0.0
  }

  /// How the swipe ends once the fingers lift.
  package struct Ending: Equatable, Sendable {
    /// Placed under the panel before the pictures settle: where the windows end.
    package var placements: [Placement] = []
    package var revealed: PictureSlide?
    /// Where the pictures settle: 1 on the neighbour, 0 back where they began.
    package var progress = 0.0
    /// The share of a whole slide's duration the settle takes.
    package var share = 0.0
    /// The workspace the swipe ends on; nil, it stays.
    package var target: Int?
  }

  package private(set) var prev: Side
  package private(set) var next: Side
  /// How far the pictures have moved, in display widths: -1 has the next workspace fully in
  /// view, 1 the previous one, as `SwipeSession.offset`.
  package private(set) var offset = 0.0
  /// The side whose windows are out of their parked spots, under the panel.
  private var shownSide: ScrollDirection?

  package init(prev: Side, next: Side) {
    self.prev = prev
    self.next = next
  }

  /// The windows the swipe may move.
  package var windows: Set<WindowID> {
    Set((prev.plan.finals + next.plan.finals).map(\.id))
  }

  /// What the panel covers the display with first: the current workspace's pictures, the same
  /// on either side.
  package var cover: PictureSlide { next.pictures }

  /// The windows' swipe, for when the pictures can't be taken.
  package var windowsSwipe: SwipeTarget { .workspaceRow(prev: prev.plan, next: next.plan) }

  /// Orders the pictures of both sides as `PictureSlide.stack(_:)` does, and says which windows
  /// erwind tracks.
  package mutating func stack(_ frontToBack: [WindowID], tracked: Set<WindowID>) {
    prev.pictures.stack(frontToBack)
    next.pictures.stack(frontToBack)
    prev.pictures.tracked = tracked
    next.pictures.tracked = tracked
  }

  /// Takes the fingers' travel, in trackpad widths; `distance` of travel moves a whole display
  /// width.
  package mutating func move(travel: Double, distance: Double) {
    offset = min(1, max(-1, travel / distance))
  }

  package mutating func step() -> Step {
    let (placements, revealed) = show(ScrollDirection(revealedBy: offset))
    return Step(placements: placements, revealed: revealed, progress: abs(offset))
  }

  /// Where the swipe settles when the fingers lift at `velocity` (trackpad widths per second).
  package mutating func end(velocity: Double, distance: Double) -> Ending {
    let point = Snap.target(
      offset: offset, velocity: velocity / distance, points: [-1, 0, 1],
      flickVelocity: SwipeSession.flickVelocity)
    // A flick may head for a side whose windows haven't come out yet.
    let side = ScrollDirection(revealedBy: point) ?? shownSide
    var ending = Ending()
    (ending.placements, ending.revealed) = show(side)
    guard let side else { return ending }
    let progress = ScrollDirection(revealedBy: offset) == side ? abs(offset) : 0
    if point == 0 {
      ending.placements += self[side].plan.returns
      shownSide = nil
      ending.share = max(progress, SwipeSession.returnShare)
    } else {
      ending.progress = 1
      ending.share = 1 - progress
      ending.target = self[side].plan.target
    }
    return ending
  }

  /// Where the windows go when the swipe is cut short: back where they were when it began.
  package func abandon() -> [Placement] {
    shownSide.map { self[$0].plan.returns } ?? []
  }

  /// Gets the windows of `side` out under the panel, after putting back those of the side shown
  /// so far, if that was another.
  private mutating func show(_ side: ScrollDirection?) -> ([Placement], PictureSlide?) {
    guard side != shownSide else { return ([], nil) }
    var placements = shownSide.map { self[$0].plan.returns } ?? []
    var revealed: PictureSlide?
    if let side {
      placements += self[side].plan.finals
      revealed = self[side].pictures
    }
    shownSide = side
    return (placements, revealed)
  }

  private subscript(side: ScrollDirection) -> Side {
    side == .next ? next : prev
  }
}
