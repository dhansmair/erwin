import CoreGraphics
import Testing

@testable import ErwinCore

/// A display 1000 points wide with another display beside it, and an 800-point slot cut by that
/// edge: a quarter of it is 200 points.
@Suite("DisplayInfo")
struct DisplayInfoTests {
  private func display(_ side: DisplaySide) -> DisplayInfo {
    var display = DisplayInfo(
      id: 1, frame: CGRect(x: 0, y: 0, width: 1000, height: 600),
      visibleFrame: CGRect(x: 0, y: 0, width: 1000, height: 600))
    display.neighbours = [side]
    return display
  }

  private func slot(_ left: CGFloat) -> CGRect {
    CGRect(x: left, y: 0, width: 800, height: 600)
  }

  @Test func aSlotAtMostAQuarterPastAnEdgeWithANeighbourIsInView() {
    #expect(display(.left).shows(slot(-200)))
    #expect(display(.right).shows(slot(400)))
  }

  @Test func aSlotFurtherPastIsNot() {
    #expect(!display(.left).shows(slot(-201)))
    #expect(!display(.right).shows(slot(401)))
  }

  @Test func aSlotPastAFreeEdgeIsInViewWhileAnyOfItShows() {
    #expect(display(.right).shows(slot(-799)))
    #expect(!display(.right).shows(slot(-800)))
  }
}
