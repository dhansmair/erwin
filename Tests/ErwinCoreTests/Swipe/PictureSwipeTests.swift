import CoreGraphics
import Testing

@testable import ErwinCore

/// A 1000 × 600 display with no neighbour: window 1 is on screen, window 2 on the previous
/// workspace (0), window 3 on the next (2).
@Suite("PictureSwipe")
struct PictureSwipeTests {
  private static let area = CGRect(x: 0, y: 0, width: 1000, height: 600)
  private let display = DisplayInfo(id: 1, frame: Self.area, visibleFrame: Self.area)
  /// A whole display width per trackpad width, so travel and offset are the same number.
  private let distance = 1.0

  private func side(to target: Int, _ direction: ScrollDirection, entering: UInt32)
    -> PictureSwipe.Side
  {
    let windows = PictureSlide.Windows(
      leaving: [Placement(id: WindowID(1), frame: Self.area)],
      entering: [Placement(id: WindowID(entering), frame: Self.area)])
    let plan = SlidePlan(
      to: target, motion: .slides(direction), leaving: windows.leaving,
      entering: windows.entering, on: display)
    let pictures = PictureSlide(
      plan: plan, windows: windows, request: PictureSlide.Request(direction: direction),
      scale: 1, on: display)
    return PictureSwipe.Side(plan: plan, pictures: pictures!)
  }

  private var prev: PictureSwipe.Side { side(to: 0, .prev, entering: 2) }
  private var next: PictureSwipe.Side { side(to: 2, .next, entering: 3) }
  private var swipe: PictureSwipe { PictureSwipe(prev: prev, next: next) }

  @Test func aSideComingIntoViewHasItsWindowsPlacedUnderThePanelOnce() {
    var swipe = swipe
    swipe.move(travel: -0.25, distance: distance)
    let first = swipe.step()
    #expect(first.placements == next.plan.finals)
    #expect(first.revealed == next.pictures)
    #expect(first.progress == 0.25)
    swipe.move(travel: -0.5, distance: distance)
    let second = swipe.step()
    #expect(second.placements.isEmpty)
    #expect(second.revealed == nil)
    #expect(second.progress == 0.5)
  }

  @Test func nothingIsPlacedBeforeTheFingersMove() {
    var swipe = swipe
    #expect(swipe.step() == PictureSwipe.Step())
  }

  @Test func turningBackBringsOutTheOtherSideAndLeavesTheFirstOut() {
    var swipe = swipe
    swipe.move(travel: -0.25, distance: distance)
    _ = swipe.step()
    swipe.move(travel: 0.25, distance: distance)
    let step = swipe.step()
    #expect(step.placements == prev.plan.finals)
    #expect(step.revealed == prev.pictures)
  }

  /// The pictures of a side are taken once: back on it, they show again with nothing moved.
  @Test func turningBackToASideShownBeforeMovesNoWindow() {
    var swipe = swipe
    for travel in [-0.25, 0.25] {
      swipe.move(travel: travel, distance: distance)
      _ = swipe.step()
    }
    swipe.move(travel: -0.25, distance: distance)
    let step = swipe.step()
    #expect(step.placements.isEmpty)
    #expect(step.revealed == next.pictures)
  }

  @Test func fingersBackAtTheMiddleChangeNothing() {
    var swipe = swipe
    swipe.move(travel: -0.25, distance: distance)
    _ = swipe.step()
    swipe.move(travel: 0, distance: distance)
    let step = swipe.step()
    #expect(step.placements.isEmpty)
    #expect(step.revealed == nil)
  }

  @Test func settlingOnASidePutsTheOtherSidesWindowsAway() {
    var swipe = swipe
    for travel in [0.25, -0.75] {
      swipe.move(travel: travel, distance: distance)
      _ = swipe.step()
    }
    let ending = swipe.end(velocity: 0, distance: distance)
    #expect(ending.target == 2)
    let parked = prev.plan.returns.filter { $0.id == WindowID(2) }
    #expect(ending.placements == parked, "window 1 stays parked where the next side put it")
  }

  @Test func goingBackWithBothSidesOutPutsEveryWindowBackOnce() {
    var swipe = swipe
    for travel in [0.25, -0.25] {
      swipe.move(travel: travel, distance: distance)
      _ = swipe.step()
    }
    let ending = swipe.end(velocity: 0, distance: distance)
    #expect(ending.target == nil)
    #expect(ending.placements.map(\.id) == [WindowID(1), WindowID(2), WindowID(3)])
    let nextOwn = next.plan.returns.filter { $0.id != WindowID(1) }
    #expect(ending.placements == prev.plan.returns + nextOwn)
  }

  @Test func theFingersGoNoFurtherThanTheNeighbour() {
    var swipe = swipe
    swipe.move(travel: -3, distance: distance)
    #expect(swipe.step().progress == 1)
  }

  @Test func pastHalfwayItSettlesOnTheNeighbourFromWhereItIs() {
    var swipe = swipe
    swipe.move(travel: -0.75, distance: distance)
    _ = swipe.step()
    let ending = swipe.end(velocity: 0, distance: distance)
    #expect(ending.placements.isEmpty, "placed when the side came out")
    #expect(ending.progress == 1)
    #expect(ending.share == 0.25)
    #expect(ending.target == 2)
  }

  @Test func beforeHalfwayItGoesBackWithTheWindowsPutBack() {
    var swipe = swipe
    swipe.move(travel: -0.25, distance: distance)
    _ = swipe.step()
    let ending = swipe.end(velocity: 0, distance: distance)
    #expect(ending.placements == next.plan.returns)
    #expect(ending.progress == 0)
    #expect(ending.share == SwipeSession.returnShare, "at least the return's share")
    #expect(ending.target == nil)
    #expect(swipe.abandon().isEmpty, "nothing out any more")
  }

  @Test func aFlickBringsOutTheSideItHeadsFor() {
    var swipe = swipe
    let ending = swipe.end(velocity: 2, distance: distance)
    #expect(ending.placements == prev.plan.finals)
    #expect(ending.revealed == prev.pictures)
    #expect(ending.target == 0)
    #expect(ending.share == 1, "from the start")
  }

  @Test func abandoningPutsTheShownSideBack() {
    var swipe = swipe
    #expect(swipe.abandon().isEmpty)
    swipe.move(travel: 0.4, distance: distance)
    _ = swipe.step()
    #expect(swipe.abandon() == prev.plan.returns)
  }

  @Test func withoutPicturesTheWindowsSwipeOrOneAboveTheOtherItSteps() {
    #expect(swipe.fallback == .windows(.workspaceRow(prev: prev.plan, next: next.plan)))
    #expect(PictureSwipe(prev: prev, next: next, axis: .vertical).fallback == .steps)
  }

  @Test func thePicturesStartWhereTheFingersAreWhenThePanelComesUp() {
    var swipe = swipe
    swipe.move(travel: -0.2, distance: distance)
    swipe.startDrawing()
    #expect(swipe.step().progress == 0, "the screen as it is")
    swipe.move(travel: -0.6, distance: distance)
    #expect(abs(swipe.step().progress - 0.5) < 1e-9, "half of the rest of the way")
    swipe.move(travel: -1, distance: distance)
    #expect(swipe.step().progress == 1)
  }

  @Test func turningBackPastTheMiddleAfterALateStartDoesntJump() {
    var swipe = swipe
    swipe.move(travel: -0.2, distance: distance)
    swipe.startDrawing()
    swipe.move(travel: -0.1, distance: distance)
    #expect(swipe.step().progress == 0)
    swipe.move(travel: 0.25, distance: distance)
    #expect(swipe.step().progress == 0.25, "the other side, from the middle")
  }

  @Test func aLateStartSettlesFromWhereThePicturesAre() {
    var swipe = swipe
    swipe.move(travel: -0.2, distance: distance)
    swipe.startDrawing()
    swipe.move(travel: -0.6, distance: distance)
    _ = swipe.step()
    #expect(abs(swipe.end(velocity: 0, distance: distance).share - 0.5) < 1e-9)
  }

  @Test func itMayMoveTheWindowsOfBothSides() {
    #expect(swipe.windows == [WindowID(1), WindowID(2), WindowID(3)])
  }
}
