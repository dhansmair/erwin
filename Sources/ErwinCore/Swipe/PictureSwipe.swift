/// A trackpad swipe between workspaces shown with pictures (`slides.mode = "pictures"`):
/// a panel covers the display with the current workspace's pictures, which follow the fingers,
/// and the windows only move under it. When a side first shows, its windows go to their slots
/// (a parked window's picture is blank) and the current ones park, the plan's `finals`. They stay
/// out until the fingers lift, so turning back and forth shows the pictures already taken rather
/// than moving the windows and taking them again. On release the pictures settle on the neighbour
/// or back, as `Snap` decides for the windows' swipe, and the windows out that don't belong where
/// it settles go back, their `returns`. On workspaces one above the other it is a swipe up
/// or down, the pictures moving vertically. It decides; the caller places the windows and drives
/// the panel.
package struct PictureSwipe: Equatable, Sendable {
  /// What the swipe becomes if the pictures can't be taken.
  package enum Fallback: Equatable, Sendable {
    /// The windows themselves follow the fingers.
    case windows(SwipeTarget)
    /// Nothing follows the fingers, and the workspace switches as they lift: windows can't move
    /// vertically.
    case steps
  }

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
  package let axis: WorkspaceAxis
  /// How far the pictures have moved, in display widths: -1 has the next workspace fully in
  /// view, 1 the previous one, as `SwipeSession.offset`.
  package private(set) var offset = 0.0
  /// The side whose pictures the panel shows.
  private var shownSide: ScrollDirection?
  /// The sides whose windows are out of their parked spots, under the panel.
  private var outSides: Set<ScrollDirection> = []
  /// The side the fingers were on when the panel came up, and where on it: the pictures start
  /// there from the screen as it is (`LateStart`).
  private var lateSide: ScrollDirection?
  private var lateStart = LateStart(at: 0)

  package init(prev: Side, next: Side, axis: WorkspaceAxis = .horizontal) {
    self.prev = prev
    self.next = next
    self.axis = axis
  }

  /// The windows the swipe may move.
  package var windows: Set<WindowID> {
    Set((prev.plan.finals + next.plan.finals).map(\.id))
  }

  /// What the panel covers the display with first: the current workspace's pictures, the same
  /// on either side.
  package var cover: PictureSlide { next.pictures }

  package var fallback: Fallback {
    switch axis {
    case .horizontal: .windows(.workspaceRow(prev: prev.plan, next: next.plan))
    case .vertical: .steps
    }
  }

  /// Orders the pictures of both sides as `PictureSlide.stack(_:)` does, and says which windows
  /// erwind tracks.
  package mutating func stack(_ frontToBack: [WindowID], tracked: Set<WindowID>) {
    prev.pictures.stack(frontToBack)
    next.pictures.stack(frontToBack)
    prev.pictures.tracked = tracked
    next.pictures.tracked = tracked
  }

  /// Takes the fingers' travel (`SwipeUpdate`); `distance` of travel moves a whole workspace.
  package mutating func move(travel: Double, distance: Double) {
    offset = min(1, max(-1, travel / distance))
  }

  /// The panel is up, its first frame the screen as it is, wherever the fingers have gone by
  /// then; the rest of their way on that side goes the whole way.
  package mutating func startDrawing() {
    lateSide = ScrollDirection(revealedBy: offset)
    lateStart = LateStart(at: abs(offset))
  }

  package mutating func step() -> Step {
    let (placements, revealed) = show(ScrollDirection(revealedBy: offset))
    return Step(placements: placements, revealed: revealed, progress: drawn(offset))
  }

  /// Where the swipe settles when the fingers lift at `velocity`, in the travel's units a second.
  package mutating func end(velocity: Double, distance: Double) -> Ending {
    let point = Snap.target(
      offset: offset, velocity: velocity / distance, points: [-1, 0, 1],
      flickVelocity: SwipeSession.flickVelocity)
    // A flick may head for a side whose windows haven't come out yet.
    let side = ScrollDirection(revealedBy: point) ?? shownSide
    var ending = Ending()
    (ending.placements, ending.revealed) = show(side)
    guard let side else { return ending }
    let progress = ScrollDirection(revealedBy: offset) == side ? drawn(offset) : 0
    if point == 0 {
      ending.placements += abandon()
      shownSide = nil
      outSides = []
      ending.share = max(progress, SwipeSession.returnShare)
    } else {
      ending.placements += putAway(besides: side)
      ending.progress = 1
      ending.share = 1 - progress
      ending.target = self[side].plan.target
    }
    return ending
  }

  /// Where the windows go when the swipe is cut short: back where they were when it began. The
  /// current workspace's windows are in both sides' returns, at the same frames.
  package func abandon() -> [Placement] {
    var placed = Set<WindowID>()
    return [ScrollDirection.prev, .next].filter(outSides.contains)
      .flatMap { self[$0].plan.returns }
      .filter { placed.insert($0.id).inserted }
  }

  /// Shows the pictures of `side`, getting its windows out under the panel the first time.
  private mutating func show(_ side: ScrollDirection?) -> ([Placement], PictureSlide?) {
    guard let side, side != shownSide else { return ([], nil) }
    shownSide = side
    let placements = outSides.insert(side).inserted ? self[side].plan.finals : []
    return (placements, self[side].pictures)
  }

  /// The windows of the other side, if they are out, back to their parked spots: those the swipe
  /// settles on, and the current workspace's, `side`'s windows already have where they end.
  private func putAway(besides side: ScrollDirection) -> [Placement] {
    let other = side.opposite
    guard outSides.contains(other) else { return [] }
    let placed = Set(self[side].plan.finals.map(\.id))
    return self[other].plan.returns.filter { !placed.contains($0.id) }
  }

  /// How far along its side the pictures are for the fingers at `offset`: on the side they were
  /// on when the panel came up, from there; on the other, from the middle, where both are 0.
  private func drawn(_ offset: Double) -> Double {
    guard let lateSide, ScrollDirection(revealedBy: offset) == lateSide else { return abs(offset) }
    return lateStart.drawn(at: abs(offset))
  }

  private subscript(side: ScrollDirection) -> Side {
    side == .next ? next : prev
  }
}
