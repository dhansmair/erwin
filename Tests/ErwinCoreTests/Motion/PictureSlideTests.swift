import CoreGraphics
import Testing

@testable import ErwinCore

@Suite("PictureSlide")
struct PictureSlideTests {
  private let display = DisplayInfo(
    id: 1, frame: CGRect(x: 0, y: 0, width: 1800, height: 1169),
    visibleFrame: CGRect(x: 55, y: 38, width: 1745, height: 1131))
  private let left = Placement(
    id: WindowID(1), frame: CGRect(x: 55, y: 38, width: 870, height: 1131))
  private let right = Placement(
    id: WindowID(2), frame: CGRect(x: 925, y: 38, width: 875, height: 1131))
  private let slot = Placement(
    id: WindowID(3), frame: CGRect(x: 55, y: 38, width: 1745, height: 1131))

  private var windows: PictureSlide.Windows {
    PictureSlide.Windows(leaving: [left, right], entering: [slot])
  }

  private func plan(on display: DisplayInfo, _ direction: ScrollDirection = .next) -> SlidePlan {
    SlidePlan(
      to: 1, motion: .slides(direction), leaving: [left, right], entering: [slot], on: display)
  }

  private func slide(
    _ request: PictureSlide.Request, on display: DisplayInfo? = nil, scale: Double = 1
  ) -> PictureSlide? {
    let display = display ?? self.display
    return PictureSlide(
      plan: plan(on: display, request.direction), windows: windows, request: request,
      scale: scale, on: display)
  }

  @Test(arguments: [
    PictureSlide.Request(direction: .next, isCarry: true),
    PictureSlide.Request(direction: .prev, isInstant: true),
  ])
  func aCarryOrAnInstantSwitchIsNoPictureSlide(request: PictureSlide.Request) {
    #expect(slide(request) == nil)
  }

  @Test(arguments: [(ScrollDirection.next, -1745.0), (.prev, 1745)])
  func theGroupsTravelTheVisibleFramesWidth(direction: ScrollDirection, distance: Double) {
    let slide = slide(PictureSlide.Request(direction: direction))
    #expect(slide?.leavingMotion.startOffset == .zero)
    #expect(slide?.leavingMotion.endOffset == CGVector(dx: distance, dy: 0))
    #expect(slide?.enteringMotion.startOffset == CGVector(dx: -distance, dy: 0))
    #expect(slide?.enteringMotion.endOffset == .zero)
  }

  @Test(arguments: [(ScrollDirection.next, -1131.0), (.prev, 1131)])
  func workspacesOneAboveTheOtherSlideTheVisibleFramesHeight(
    direction: ScrollDirection, distance: Double
  ) {
    let request = PictureSlide.Request(direction: direction, axis: .vertical)
    let slide = PictureSlide(
      plan: SlidePlan(
        to: 1, motion: SlideMotion(direction, along: .vertical), leaving: [left, right],
        entering: [slot], on: display),
      windows: windows, request: request, scale: 1, on: display)
    #expect(slide?.leavingMotion.endOffset == CGVector(dx: 0, dy: distance))
    #expect(slide?.enteringMotion.startOffset == CGVector(dx: 0, dy: -distance))
    #expect(slide?.finals == plan(on: display, direction).finals, "the windows end the same")
  }

  @Test func aVerticalOffsetMovesBothGroupsAlongIt() {
    let slide = PictureSlide(
      windows, finals: [], on: display, offset: CGVector(dx: 0, dy: -1169), scale: 1)
    #expect(slide.leavingMotion.endOffset == CGVector(dx: 0, dy: -1169))
    #expect(slide.enteringMotion.startOffset == CGVector(dx: 0, dy: 1169))
    #expect(slide.enteringMotion.endOffset == .zero)
  }

  @Test func theLeavingGroupShrinksAndTheEnteringOneGrows() {
    let slide = slide(PictureSlide.Request(direction: .next), scale: 0.9)
    #expect(slide?.leavingMotion.startScale == 1)
    #expect(slide?.leavingMotion.endScale == 0.9)
    #expect(slide?.enteringMotion.startScale == 0.9)
    #expect(slide?.enteringMotion.endScale == 1)
  }

  @Test(arguments: [
    (0.0, CGVector(dx: 1745, dy: 0), 0.5), (0.25, CGVector(dx: 1308.75, dy: 0), 0.625),
    (1, .zero, 1),
  ])
  func aGroupPartOfTheWayIsThatShareFromItsStart(
    progress: Double, offset: CGVector, scale: Double
  ) throws {
    let motion = try #require(
      slide(PictureSlide.Request(direction: .next), scale: 0.5)?.enteringMotion)
    #expect(motion.offset(at: progress) == offset)
    #expect(motion.scale(at: progress) == scale)
  }

  @Test func theWindowsEndWhereThePlanPutsThem() {
    var plan = plan(on: display)
    let unseen = Placement(id: WindowID(4), frame: CGRect(x: 300, y: 38, width: 800, height: 600))
    plan.park(unseen: [unseen], on: display)
    let slide = PictureSlide(
      plan: plan, windows: windows, request: PictureSlide.Request(direction: .next), scale: 1,
      on: display)
    #expect(slide?.finals == plan.finals)
    #expect(slide?.leaving == [left, right])
    #expect(slide?.entering == [slot])
  }

  @Test func besideANeighbourItSlidesToTheJumpingPlansFinals() {
    var beside = display
    beside.neighbours = [.right]
    beside.parkingEdge = .left
    let slide = slide(PictureSlide.Request(direction: .next), on: beside)
    #expect(slide?.finals == plan(on: beside).finals)
    #expect(slide?.leavingMotion.endOffset == CGVector(dx: -1745, dy: 0))
  }

  @Test func eachGroupIsFrontFirstWithUnlistedWindowsBehindInTheirOrder() {
    let floating = Placement(
      id: WindowID(5), frame: CGRect(x: 300, y: 300, width: 400, height: 300))
    var slide = PictureSlide(
      PictureSlide.Windows(leaving: [left, right, floating], entering: [slot]), finals: [],
      on: display, offset: CGVector(dx: -1800, dy: 0), scale: 1)
    slide.stack([WindowID(9), WindowID(2), WindowID(3)])
    #expect(slide.leaving.map(\.id) == [WindowID(2), WindowID(1), WindowID(5)])
    #expect(slide.entering == [slot])
  }
}
