import CoreGraphics
import Testing

@testable import ErwinCore

/// Window 3 goes from the lower half of a display above (0, -600) onto one below, in 1000 × 600
/// each: on the display it leaves, 1 takes the whole display; on the one below, 4 makes room on
/// the left half and 3 lands on the right half.
@Suite("Transition: carrying a window onto another display")
struct TransitionCarryTests {
  private static let aboveTop = CGRect(x: 0, y: -600, width: 1000, height: 300)
  private static let aboveBottom = CGRect(x: 0, y: -300, width: 1000, height: 300)
  private static let above = CGRect(x: 0, y: -600, width: 1000, height: 600)
  private static let below = CGRect(x: 0, y: 0, width: 1000, height: 600)
  private static let belowLeft = CGRect(x: 0, y: 0, width: 500, height: 600)
  private static let belowRight = CGRect(x: 500, y: 0, width: 500, height: 600)
  private static let upper = DisplayInfo(id: 2, frame: above, visibleFrame: above)
  private static let lower = DisplayInfo(id: 1, frame: below, visibleFrame: below)

  private let carry = Transition(
    carrying: Placement(id: WindowID(3), frame: Self.aboveBottom), from: Self.upper,
    into: Self.belowRight, on: Self.lower,
    retiling: [
      Placement(id: WindowID(1), frame: Self.aboveTop),
      Placement(id: WindowID(3), frame: Self.aboveBottom),
      Placement(id: WindowID(4), frame: Self.below),
    ],
    to: [
      Placement(id: WindowID(1), frame: Self.above),
      Placement(id: WindowID(4), frame: Self.belowLeft),
      Placement(id: WindowID(3), frame: Self.belowRight),
    ],
    duration: .milliseconds(250))

  private var legs: [Track] { carry.tracks.filter { $0.id == WindowID(3) } }

  @Test func theWindowGoesToTheBorderSpeedingUpThenFromItIntoItsSlotEasingOut() throws {
    #expect(legs.count == 2)
    let (toBorder, fromBorder) = (try #require(legs.first), try #require(legs.last))
    let crossing = BorderCrossing(
      from: Self.aboveBottom, on: Self.upper, to: Self.belowRight, on: Self.lower)
    #expect(toBorder.start == Self.aboveBottom.origin && toBorder.end == crossing.exit.origin)
    #expect(fromBorder.start == crossing.entry.origin && fromBorder.end == Self.belowRight.origin)
    #expect(toBorder.pace == .easeIn && fromBorder.pace == .easeOut)
    #expect(toBorder.span.lowerBound == CarryTiming.window.lowerBound)
    #expect(toBorder.span.upperBound == fromBorder.span.lowerBound, "it jumps between the two")
    #expect(fromBorder.span.upperBound == CarryTiming.window.upperBound)
  }

  @Test func neitherLegReachesPastItsDisplay() {
    let (exit, entry) = (legs[0].end, legs[1].start)
    #expect(Self.above.contains(CGRect(origin: exit, size: CGSize(width: 500, height: 300))))
    #expect(Self.below.contains(CGRect(origin: entry, size: CGSize(width: 500, height: 300))))
  }

  @Test func bothDisplaysRetileFirst() {
    let others = carry.tracks.filter { $0.id != WindowID(3) }
    #expect(Set(others.map(\.id)) == [WindowID(1), WindowID(4)])
    #expect(others.allSatisfy { $0.span == CarryTiming.others && $0.pace == .easeInOut })
  }

  @Test func everyWindowEndsInItsSlot() {
    #expect(Set(carry.finals.map(\.id)) == [WindowID(1), WindowID(4), WindowID(3)])
    #expect(carry.finals.contains(Placement(id: WindowID(3), frame: Self.belowRight)))
    #expect(carry.duration == .milliseconds(250))
  }

  @Test func theWindowStartsWhereItIsNotAtTheBorder() {
    #expect(carry.startFrames[WindowID(3)] == Self.aboveBottom)
  }

  @Test func evenIntoASlotJustPastTheBorderBothLegsTakeTime() throws {
    let justBelow = CGRect(x: 0, y: 0, width: 1000, height: 300)
    let carry = Transition(
      carrying: Placement(id: WindowID(3), frame: Self.aboveTop), from: Self.upper,
      into: justBelow, on: Self.lower, retiling: [], to: [], duration: .milliseconds(250))
    let legs = carry.tracks.filter { $0.id == WindowID(3) }
    let shortest = (CarryTiming.window.upperBound - CarryTiming.window.lowerBound) * 0.25
    #expect(legs.count == 2)
    #expect(legs.allSatisfy { $0.span.upperBound - $0.span.lowerBound >= shortest - 1e-9 })
  }

  /// The window already has the size it crosses at (as wide as its slot, as tall as the display
  /// it leaves): the first leg keeps it, and the window's start says so, not the slot's taller one.
  @Test func aWindowAlreadyAtItsCrossingSizeStartsAtItsOwnSize() {
    let taller = CGRect(x: 0, y: 0, width: 1000, height: 800)
    let lower = DisplayInfo(id: 1, frame: taller, visibleFrame: taller)
    let window = CGRect(x: 0, y: -600, width: 500, height: 600)
    let carry = Transition(
      carrying: Placement(id: WindowID(3), frame: window), from: Self.upper,
      into: CGRect(x: 500, y: 0, width: 500, height: 800), on: lower, retiling: [], to: [],
      duration: .milliseconds(250))
    #expect(carry.startFrames[WindowID(3)] == window)
  }
}
