import CoreGraphics
import Testing

@testable import ErwinCore

/// A display of 1000 × 600 at the origin, and another of 1200 × 800 beside it on each side.
@Suite("BorderCrossing")
struct BorderCrossingTests {
  private static let home = DisplayInfo(
    id: 1, frame: CGRect(x: 0, y: 0, width: 1000, height: 600),
    visibleFrame: CGRect(x: 0, y: 30, width: 1000, height: 570))
  private static let window = CGRect(x: 100, y: 130, width: 400, height: 300)

  private static func other(at origin: CGPoint) -> DisplayInfo {
    let frame = CGRect(origin: origin, size: CGSize(width: 1200, height: 800))
    return DisplayInfo(
      id: 2, frame: frame,
      visibleFrame: CGRect(x: frame.minX, y: frame.minY + 30, width: 1200, height: 770))
  }

  @Test(arguments: [
    (CGPoint(x: 0, y: -800), "above"), (CGPoint(x: 0, y: 600), "below"),
    (CGPoint(x: -1200, y: 0), "left"), (CGPoint(x: 1000, y: 0), "right"),
  ])
  func theWindowLeavesAgainstTheFacingEdgeAndEntersAgainstTheOther(
    origin: CGPoint, side: String
  ) {
    let target = Self.other(at: origin)
    let slot = CGRect(x: origin.x + 200, y: origin.y + 300, width: 400, height: 300)
    let crossing = BorderCrossing(from: Self.window, on: Self.home, to: slot, on: target)
    let (leaving, arriving) = (Self.home.visibleFrame, target.visibleFrame)
    #expect(leaving.contains(crossing.exit))
    #expect(arriving.contains(crossing.entry))
    switch side {
    case "above":
      #expect(crossing.exit.minY == leaving.minY && crossing.entry.maxY == arriving.maxY)
    case "below":
      #expect(crossing.exit.maxY == leaving.maxY && crossing.entry.minY == arriving.minY)
    case "left": #expect(crossing.exit.minX == leaving.minX && crossing.entry.maxX == arriving.maxX)
    default: #expect(crossing.exit.maxX == leaving.maxX && crossing.entry.minX == arriving.minX)
    }
  }

  @Test func aSlotTallerThanTheDisplayLeftCrossesAtThatDisplaysHeight() {
    let target = Self.other(at: CGPoint(x: 0, y: -800))
    let slot = CGRect(x: 0, y: -770, width: 1200, height: 770)
    let crossing = BorderCrossing(from: Self.window, on: Self.home, to: slot, on: target)
    #expect(crossing.exit.size == CGSize(width: 1000, height: 570))
    #expect(crossing.entry.size == crossing.exit.size)
  }

  @Test func theJumpComesAsFarAlongAsTheWayBeforeIt() {
    let target = Self.other(at: CGPoint(x: 0, y: 600))
    let slot = CGRect(x: 100, y: 630, width: 400, height: 300)
    let crossing = BorderCrossing(from: Self.window, on: Self.home, to: slot, on: target)
    // 170 points down to the bottom edge, then from the top edge straight into the slot.
    #expect(crossing.share == 1)
  }

  @Test func aDisplayMeetingItAtACornerCountsAsBeside() {
    let target = Self.other(at: CGPoint(x: 1000, y: -800))
    let slot = CGRect(x: 1200, y: -500, width: 400, height: 300)
    let crossing = BorderCrossing(from: Self.window, on: Self.home, to: slot, on: target)
    #expect(crossing.entry.minX == target.visibleFrame.minX, "it enters from the side, not below")
  }
}
