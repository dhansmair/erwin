import CoreGraphics
import Testing

@testable import ErwinCore

/// On an area 1000 points wide without gaps, a thousandth of the view is a point.
@Suite("Width limits")
struct WidthLimitsTests {
  private let area = CGRect(x: 0, y: 0, width: 1000, height: 600)

  private func learned(
    _ limits: WidthLimits = WidthLimits(), asked: CGFloat, landed: CGFloat, left: CGFloat = 0
  ) -> WidthLimits {
    limits.learning(
      asked: CGRect(x: left, y: 0, width: asked, height: 600),
      landed: CGRect(x: left, y: 0, width: landed, height: 600), in: area, gaps: LayoutGaps())
  }

  @Test func aWindowNarrowerThanAskedHasAMaximum() {
    #expect(learned(asked: 500, landed: 400) == WidthLimits(maximum: 400))
  }

  @Test func aWindowWiderThanAskedHasAMinimum() {
    #expect(learned(asked: 500, landed: 600) == WidthLimits(minimum: 600))
  }

  /// A terminal rounds to whole characters; taking that for a limit would narrow it at every
  /// placement.
  @Test(arguments: [480, 500, 520] as [CGFloat])
  func aFewPointsOffTeachNothing(landed: CGFloat) {
    #expect(learned(asked: 500, landed: landed) == WidthLimits())
  }

  /// At a display's edge macOS cuts the size itself.
  @Test func aFrameAskedForPastTheAreaTeachesNothing() {
    #expect(learned(asked: 500, landed: 300, left: 700) == WidthLimits())
  }

  /// A fixed width shows as both, from one placement asked too wide and one too narrow.
  @Test func aFixedWidthIsLearnedAsMinimumAndMaximum() {
    let fixed = learned(learned(asked: 500, landed: 400), asked: 300, landed: 400)
    #expect(fixed == WidthLimits(minimum: 400, maximum: 400))
  }

  /// The newest placement is right: a window that now takes less than its old minimum allows it.
  @Test func aNewMaximumBelowTheMinimumLowersIt() {
    #expect(
      learned(WidthLimits(minimum: 600), asked: 600, landed: 450)
        == WidthLimits(minimum: 450, maximum: 450))
  }

  @Test func aNewMinimumAboveTheMaximumRaisesIt() {
    #expect(
      learned(WidthLimits(maximum: 300), asked: 300, landed: 450)
        == WidthLimits(minimum: 450, maximum: 450))
  }

  @Test(arguments: [
    (WidthLimits(), 500, 500),
    (WidthLimits(maximum: 400), 500, 400),
    (WidthLimits(minimum: 600), 500, 600),
    (WidthLimits(minimum: 600, maximum: 400), 500, 600),
  ])
  func boundsAWidth(limits: WidthLimits, width: Int, bounded: Int) {
    #expect(limits.bounding(width) == bounded)
  }

  @Test func combinedTakesTheWidestMinimumAndTheNarrowestMaximum() {
    let combined = WidthLimits.combined([
      WidthLimits(minimum: 200, maximum: 700), WidthLimits(minimum: 300),
      WidthLimits(maximum: 600),
    ])
    #expect(combined == WidthLimits(minimum: 300, maximum: 600))
  }

  private func contradicts(_ width: CGFloat) -> Bool {
    WidthLimits(minimum: 400, maximum: 600).isContradicted(
      by: CGRect(x: 0, y: 0, width: width, height: 600), in: area, gaps: LayoutGaps())
  }

  @Test(arguments: [370, 630] as [CGFloat])
  func aReportFarOutsideTheLimitsContradictsThem(width: CGFloat) {
    #expect(contradicts(width))
  }

  @Test(arguments: [385, 400, 500, 600, 615] as [CGFloat])
  func aReportWithinTheToleranceDoesNot(width: CGFloat) {
    #expect(!contradicts(width))
  }

  @Test func noLimitsAreNeverContradicted() {
    let frame = CGRect(x: 0, y: 0, width: 100, height: 600)
    #expect(!WidthLimits().isContradicted(by: frame, in: area, gaps: LayoutGaps()))
  }

  @Test func aReportPastTheAreaContradictsNothing() {
    let frame = CGRect(x: 800, y: 0, width: 600, height: 600)
    #expect(!WidthLimits(maximum: 400).isContradicted(by: frame, in: area, gaps: LayoutGaps()))
  }
}
