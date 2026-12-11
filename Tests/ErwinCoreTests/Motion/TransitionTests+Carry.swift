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

  private let carry = Transition(
    carrying: Placement(id: WindowID(3), frame: Self.aboveBottom), into: Self.belowRight,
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

  @Test func theWindowTravelsFromWhereItIsAndLandsLastEasingOut() throws {
    let track = try #require(carry.tracks.first { $0.id == WindowID(3) })
    #expect(track.start == Self.aboveBottom.origin)
    #expect(track.end == Self.belowRight.origin)
    #expect(track.sizes == Track.Sizes(start: Self.aboveBottom.size, end: Self.belowRight.size))
    #expect(track.span == CarryTiming.window)
    #expect(track.pace == .easeOut)
  }

  @Test func bothDisplaysRetileFirst() {
    let others = carry.tracks.filter { $0.id != WindowID(3) }
    #expect(Set(others.map(\.id)) == [WindowID(1), WindowID(4)])
    #expect(others.allSatisfy { $0.span == CarryTiming.others && $0.pace == .easeInOut })
  }

  @Test func everyWindowEndsInItsSlot() {
    #expect(
      Set(carry.finals.map(\.id)) == [WindowID(1), WindowID(4), WindowID(3)])
    #expect(carry.finals.contains(Placement(id: WindowID(3), frame: Self.belowRight)))
    #expect(carry.duration == .milliseconds(250))
  }
}
