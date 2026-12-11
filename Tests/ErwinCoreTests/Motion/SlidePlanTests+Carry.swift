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
    #expect(track.span == CarryTiming.window)
    #expect(track.pace == .easeOut)
    #expect(!plan().start.contains { $0.id == carriedNow.id }, "it doesn't wait parked")
    #expect(plan().finals.contains(carriedSlot))
  }

  @Test func theWorkspacesSlideFirstAndTheWindowLandsLast() {
    let pages = plan().tracks.filter { $0.id != carriedNow.id }
    #expect(pages.count == 2)
    #expect(pages.allSatisfy { $0.span == CarryTiming.others && $0.pace == .easeInOut })
    #expect(CarryTiming.others.lowerBound < CarryTiming.window.lowerBound)
    #expect(CarryTiming.others.upperBound < CarryTiming.window.upperBound)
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
    #expect(track.span == CarryTiming.others)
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
    #expect(track.span == CarryTiming.others)
    #expect(plan.finals.contains(parked))
  }

  @Test func aWindowFromAnotherDisplayJumpsAcrossTheBorder() throws {
    let above = DisplayInfo(
      id: 2, frame: CGRect(x: 0, y: -1000, width: 1800, height: 1000),
      visibleFrame: CGRect(x: 0, y: -1000, width: 1800, height: 1000))
    let fromAbove = Placement(
      id: carriedNow.id, frame: CGRect(x: 200, y: -700, width: 800, height: 600))
    var plan = uncarried()
    plan.carry(fromAbove, from: above, on: display)
    let track = try #require(plan.tracks.first { $0.id == carriedNow.id })
    #expect(track == .across(fromAbove, from: above, into: carriedSlot.frame, on: display))
    #expect(track.jump != nil)
  }

  @Test func theDisplayLeftClosesTheGapWithThePage() throws {
    var plan = plan()
    let before = [Placement(id: WindowID(7), frame: CGRect(x: 0, y: -600, width: 900, height: 600))]
    let after = [Placement(id: WindowID(7), frame: CGRect(x: 0, y: -600, width: 1800, height: 600))]
    plan.retile(before, to: after)
    let track = try #require(plan.tracks.first { $0.id == WindowID(7) })
    #expect(track.span == CarryTiming.others)
    #expect(plan.finals.contains(after[0]))
  }
}
