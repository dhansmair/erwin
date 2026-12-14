import CoreGraphics
import Testing

@testable import ErwinCore

/// On an area 1000 points wide without gaps, a thousandth of the view is a point.
@Suite("Tiled window")
struct TiledWindowTests {
  private let area = CGRect(x: 0, y: 0, width: 1000, height: 600)
  private let id = WindowID(1)

  private func learned(
    _ window: TiledWindow? = nil, asked: CGFloat, landed: CGFloat, left: CGFloat = 0
  ) -> TiledWindow {
    (window ?? TiledWindow(id)).learningWidth(
      asked: CGRect(x: left, y: 0, width: asked, height: 600),
      landed: CGRect(x: left, y: 0, width: landed, height: 600), in: area, gaps: LayoutGaps())
  }

  @Test func aWindowNarrowerThanAskedHasAMaxWidth() {
    #expect(learned(asked: 500, landed: 400) == TiledWindow(id, maxWidth: 400))
  }

  @Test func aWindowWiderThanAskedHasAMinWidth() {
    #expect(learned(asked: 500, landed: 600) == TiledWindow(id, minWidth: 600))
  }

  /// A terminal rounds to whole characters; taking that for a limit would narrow it at every
  /// placement.
  @Test(arguments: [480, 500, 520] as [CGFloat])
  func aFewPointsOffTeachNothing(landed: CGFloat) {
    #expect(learned(asked: 500, landed: landed) == TiledWindow(id))
  }

  /// At a display's edge macOS cuts the size itself.
  @Test func aFrameAskedForPastTheAreaTeachesNothing() {
    #expect(learned(asked: 500, landed: 300, left: 700) == TiledWindow(id))
  }

  /// A fixed width shows as both, from one placement asked too wide and one too narrow.
  @Test func aFixedWidthIsLearnedAsMinAndMaxWidth() {
    let fixed = learned(learned(asked: 500, landed: 400), asked: 300, landed: 400)
    #expect(fixed == TiledWindow(id, minWidth: 400, maxWidth: 400))
  }

  /// The newest placement is right: a window that now takes less than its old minimum allows it.
  @Test func aNewMaxWidthBelowTheMinWidthLowersIt() {
    #expect(
      learned(TiledWindow(id, minWidth: 600), asked: 600, landed: 450)
        == TiledWindow(id, minWidth: 450, maxWidth: 450))
  }

  @Test func aNewMinWidthAboveTheMaxWidthRaisesIt() {
    #expect(
      learned(TiledWindow(id, maxWidth: 300), asked: 300, landed: 450)
        == TiledWindow(id, minWidth: 450, maxWidth: 450))
  }

  @Test func aColumnIsAsWideAsAllItsWindowsAllow() {
    let windows = [
      TiledWindow(WindowID(1), minWidth: 200, maxWidth: 700),
      TiledWindow(WindowID(2), minWidth: 300), TiledWindow(WindowID(3), maxWidth: 600),
    ]
    #expect(TiledWindow.width(100, allowedBy: windows) == 300)
    #expect(TiledWindow.width(500, allowedBy: windows) == 500)
    #expect(TiledWindow.width(900, allowedBy: windows) == 600)
  }

  /// A window can't be made narrower than it allows.
  @Test func theWidestMinWidthWinsOverTheNarrowestMaxWidth() {
    let windows = [
      TiledWindow(WindowID(1), maxWidth: 400), TiledWindow(WindowID(2), minWidth: 600),
    ]
    #expect(TiledWindow.width(500, allowedBy: windows) == 600)
  }

  private func contradicts(_ width: CGFloat) -> Bool {
    TiledWindow(id, minWidth: 400, maxWidth: 600).isWidthContradicted(
      by: CGRect(x: 0, y: 0, width: width, height: 600), in: area, gaps: LayoutGaps())
  }

  @Test(arguments: [370, 630] as [CGFloat])
  func aReportFarOutsideItsWidthsContradictsThem(width: CGFloat) {
    #expect(contradicts(width))
  }

  @Test(arguments: [385, 400, 500, 600, 615] as [CGFloat])
  func aReportWithinTheToleranceDoesNot(width: CGFloat) {
    #expect(!contradicts(width))
  }

  @Test func aWindowWithoutLimitsIsNeverContradicted() {
    let frame = CGRect(x: 0, y: 0, width: 100, height: 600)
    #expect(!TiledWindow(id).isWidthContradicted(by: frame, in: area, gaps: LayoutGaps()))
  }

  @Test func aReportPastTheAreaContradictsNothing() {
    let frame = CGRect(x: 800, y: 0, width: 600, height: 600)
    #expect(
      !TiledWindow(id, maxWidth: 400).isWidthContradicted(by: frame, in: area, gaps: LayoutGaps()))
  }
}
