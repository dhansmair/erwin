import CoreGraphics

/// A workspace slide shown with pictures: a panel covers `display` with pictures of the
/// `leaving` windows, the windows are placed at `finals` under it, pictures of the `entering`
/// ones join, and the two groups move as `leavingMotion` and `enteringMotion` say before the
/// panel lifts. Each group is drawn front first once `stack(_:)` has ordered it.
package struct PictureSlide: Equatable, Sendable {
  /// The windows in the pictures: the leaving ones where they are, the entering ones in their
  /// slots.
  package struct Windows: Equatable, Sendable {
    package var leaving: [Placement]
    package var entering: [Placement]

    package init(leaving: [Placement], entering: [Placement]) {
      self.leaving = leaving
      self.entering = entering
    }
  }

  /// How one group of pictures moves: offset from its windows' frames and scaled about its own
  /// middle, from the start values to the end ones.
  package struct GroupMotion: Equatable, Sendable {
    package let startOffset: CGVector
    package let endOffset: CGVector
    package let startScale: Double
    package let endScale: Double

    /// The offset `progress` of the way from the start, 0 at the start and 1 at the end.
    package func offset(at progress: Double) -> CGVector {
      CGVector(
        dx: startOffset.dx + (endOffset.dx - startOffset.dx) * progress,
        dy: startOffset.dy + (endOffset.dy - startOffset.dy) * progress)
    }

    package func scale(at progress: Double) -> Double {
      startScale + (endScale - startScale) * progress
    }
  }

  /// The switch a slide is for, apart from its plan.
  package struct Request: Equatable, Sendable {
    package var direction: ScrollDirection
    /// The way the display's workspaces lie, and so the way the pictures travel.
    package var axis: WorkspaceAxis = .horizontal
    package var isCarry = false
    package var isInstant = false

    package init(
      direction: ScrollDirection, axis: WorkspaceAxis = .horizontal, isCarry: Bool = false,
      isInstant: Bool = false
    ) {
      self.direction = direction
      self.axis = axis
      self.isCarry = isCarry
      self.isInstant = isInstant
    }
  }

  package let display: DisplayInfo
  package private(set) var leaving: [Placement]
  package private(set) var entering: [Placement]
  /// Where every window of the switch ends up, the unseen ones included.
  package let finals: [Placement]
  /// Every window erwind tracks, on any workspace. The other windows on the display stay where
  /// they are through the slide, as they would with the windows sliding, so their pictures stay
  /// in place.
  package var tracked: Set<WindowID> = []
  package let leavingMotion: GroupMotion
  package let enteringMotion: GroupMotion

  /// The leaving group moves by `offset` and shrinks to `scale`; the entering one comes from
  /// `offset` away on the other side, grown from `scale`.
  package init(
    _ windows: Windows, finals: [Placement], on display: DisplayInfo, offset: CGVector,
    scale: Double
  ) {
    self.display = display
    leaving = windows.leaving
    entering = windows.entering
    self.finals = finals
    leavingMotion = GroupMotion(
      startOffset: .zero, endOffset: offset, startScale: 1, endScale: scale)
    enteringMotion = GroupMotion(
      startOffset: CGVector(dx: -offset.dx, dy: -offset.dy), endOffset: .zero,
      startScale: scale, endScale: 1)
  }

  /// The pictures for the switch `plan` makes on the row of workspaces, or nil where the switch
  /// can't be shown with them: a carried window can come from another display, which the panel
  /// doesn't cover, and an instant switch has no slide. The groups travel along the request's
  /// axis as far as the windows would on a row, the visible frame's width (its height for
  /// workspaces one above the other, which windows can't slide along), over a panel that covers
  /// the visible frame. The plan's finals are the same whether it slides or jumps, so a display
  /// with a neighbour beside it slides too.
  package init?(
    plan: SlidePlan, windows: Windows, request: Request, scale: Double, on display: DisplayInfo
  ) {
    guard !request.isCarry, !request.isInstant else { return nil }
    let offset: CGVector
    switch request.axis {
    case .horizontal:
      offset = CGVector(
        dx: request.direction.outgoingOffset(distance: display.visibleFrame.width), dy: 0)
    case .vertical:
      offset = CGVector(
        dx: 0, dy: request.direction.outgoingOffset(distance: display.visibleFrame.height))
    }
    self.init(windows, finals: plan.finals, on: display, offset: offset, scale: scale)
  }

  /// Orders each group front first as `frontToBack` has them; a window it doesn't list goes
  /// behind, in the order it had.
  package mutating func stack(_ frontToBack: [WindowID]) {
    let rank = Dictionary(
      frontToBack.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
    func ordered(_ group: [Placement]) -> [Placement] {
      group.enumerated()
        .sorted {
          (rank[$0.element.id] ?? .max, $0.offset) < (rank[$1.element.id] ?? .max, $1.offset)
        }
        .map(\.element)
    }
    leaving = ordered(leaving)
    entering = ordered(entering)
  }
}
