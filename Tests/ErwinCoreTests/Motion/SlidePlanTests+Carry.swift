import CoreGraphics
import Testing

@testable import ErwinCore

/// Window 1 stays on the workspace leaving, 3 waits on the one coming in, and 2 is carried from
/// its frame on screen into a shorter slot there.
@Suite("SlidePlan carrying a window")
struct SlidePlanCarryTests {
  private let display = DisplayInfo(
    id: 1, frame: CGRect(x: 0, y: 0, width: 1800, height: 1169),
    visibleFrame: CGRect(x: 55, y: 38, width: 1745, height: 1131))
  private let staying = Placement(
    id: WindowID(1), frame: CGRect(x: 55, y: 38, width: 870, height: 1131))
  private let carriedNow = Placement(
    id: WindowID(2), frame: CGRect(x: 930, y: 38, width: 870, height: 1131))
  private let carriedSlot = Placement(
    id: WindowID(2), frame: CGRect(x: 930, y: 38, width: 870, height: 560))
  private let waiting = Placement(
    id: WindowID(3), frame: CGRect(x: 55, y: 38, width: 870, height: 1131))

  private func uncarried(on display: DisplayInfo? = nil) -> SlidePlan {
    SlidePlan(
      to: 1, direction: .next, leaving: [staying], entering: [waiting, carriedSlot],
      on: display ?? self.display)
  }

  private func plan(on display: DisplayInfo? = nil) -> SlidePlan {
    var plan = uncarried(on: display)
    plan.carry(carriedNow)
    return plan
  }

  @Test func theCarriedWindowTravelsFromWhereItIsToItsSlotEarlyAndEasingOut() throws {
    let track = try #require(plan().tracks.first { $0.id == carriedNow.id })
    #expect(track.start == carriedNow.frame.origin)
    #expect(track.end == carriedSlot.frame.origin)
    #expect(track.sizes == Track.Sizes(start: carriedNow.frame.size, end: carriedSlot.frame.size))
    #expect(track.span == SlidePlan.carriedSpan)
    #expect(track.pace == .easeOut)
    #expect(!plan().start.contains { $0.id == carriedNow.id }, "it doesn't wait parked")
    #expect(plan().finals.contains(carriedSlot))
  }

  @Test func theWorkspacesSlideFirstAndTheWindowLandsLast() {
    let pages = plan().tracks.filter { $0.id != carriedNow.id }
    #expect(pages.count == 2)
    #expect(pages.allSatisfy { $0.span == SlidePlan.pageSpan && $0.pace == .easeInOut })
    #expect(SlidePlan.pageSpan.lowerBound < SlidePlan.carriedSpan.lowerBound)
    #expect(SlidePlan.pageSpan.upperBound < SlidePlan.carriedSpan.upperBound)
  }

  @Test func besideANeighbourNothingChanges() {
    var beside = display
    beside.neighbours = [.right]
    beside.parkingEdge = .left
    #expect(plan(on: beside) == uncarried(on: beside))
  }

  @Test func takingOverStartsEachWindowWhereTheSlideUnderWayHasIt() throws {
    var plan = plan()
    let midway = CGRect(x: 400, y: 38, width: 870, height: 1131)
    plan.takeOver(from: [waiting.id: midway], finishing: [], on: display)
    let track = try #require(plan.tracks.first { $0.id == waiting.id })
    #expect(track.start == midway.origin)
    #expect(track.end == waiting.frame.origin)
    #expect(track.span == SlidePlan.pageSpan)
    #expect(!plan.start.contains { $0.id == waiting.id }, "it doesn't jump to its parked start")
    #expect(
      plan.tracks.first { $0.id == staying.id } == self.plan().tracks.first { $0.id == staying.id })
  }

  @Test func takingOverAtAnotherSizeResizesOnTheWay() throws {
    var plan = plan()
    let midway = CGRect(x: 930, y: 38, width: 870, height: 800)
    plan.takeOver(from: [carriedNow.id: midway], finishing: [], on: display)
    let track = try #require(plan.tracks.first { $0.id == carriedNow.id })
    #expect(track.sizes == Track.Sizes(start: midway.size, end: carriedSlot.frame.size))
    #expect(track.pace == .easeOut)
  }

  @Test func takingOverAWaitingWindowAtAnotherSizeResizesItToItsSlot() throws {
    var plan = plan()
    let midway = CGRect(x: 400, y: 38, width: 600, height: 700)
    plan.takeOver(from: [waiting.id: midway], finishing: [], on: display)
    let track = try #require(plan.tracks.first { $0.id == waiting.id })
    #expect(track.sizes == Track.Sizes(start: midway.size, end: waiting.frame.size))
  }

  @Test func theSlideTakenOverFinishesItsOtherWindowsWithThePage() throws {
    var plan = plan()
    let other = WindowID(9)
    let midway = CGRect(x: -300, y: 38, width: 870, height: 1131)
    let parked = Placement(id: other, frame: Parking.frame(for: midway, on: display))
    plan.takeOver(from: [other: midway], finishing: [parked], on: display)
    let track = try #require(plan.tracks.first { $0.id == other })
    #expect(track.start == midway.origin)
    #expect(track.end == parked.frame.origin)
    #expect(track.span == SlidePlan.pageSpan)
    #expect(plan.finals.contains(parked))
  }
}
