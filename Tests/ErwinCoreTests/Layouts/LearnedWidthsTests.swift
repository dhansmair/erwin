import CoreGraphics
import Testing

@testable import ErwinCore

/// On an area 1000 points wide without gaps, a thousandth of the view is a point.
@Suite("Learned widths")
struct LearnedWidthsTests {
  private let area = CGRect(x: 0, y: 0, width: 1000, height: 600)
  private let id = WindowID(1)

  private func learnNarrower(_ widths: inout LearnedWidths, in area: CGRect? = nil) -> Bool {
    widths.learn(
      id, asked: CGRect(x: 0, y: 0, width: 500, height: 600),
      landed: CGRect(x: 0, y: 0, width: 400, height: 600), in: area ?? self.area,
      gaps: LayoutGaps())
  }

  private func isContradicted(_ widths: LearnedWidths, width: CGFloat, in area: CGRect) -> Bool {
    widths.isContradicted(
      id, by: CGRect(x: 0, y: 0, width: width, height: 600), in: area, gaps: LayoutGaps())
  }

  @Test func learnsFromAPlacement() {
    var widths = LearnedWidths()
    #expect(learnNarrower(&widths))
    #expect(widths.window(id) == TiledWindow(id, maxWidth: 400))
    #expect(!learnNarrower(&widths), "nothing new the second time")
  }

  /// An app that reported a size it then didn't keep would teach the same mistake again.
  @Test func aDistrustedWindowTeachesNothing() {
    var widths = LearnedWidths()
    widths.distrust(id)
    #expect(!learnNarrower(&widths))
    #expect(widths.window(id) == TiledWindow(id))
  }

  @Test func aWindowThatLeftIsTrustedAgain() {
    var widths = LearnedWidths()
    widths.distrust(id)
    widths.forget(id)
    #expect(learnNarrower(&widths))
  }

  @Test func distrustFollowsTheWindowToAnotherWorkspace() {
    var other = LearnedWidths()
    other.distrust(id)
    var widths = LearnedWidths()
    widths.adopt(id, from: other)
    #expect(!learnNarrower(&widths))
  }

  @Test func aReplacingWindowTakesWhatWasLearned() {
    var widths = LearnedWidths()
    _ = learnNarrower(&widths)
    widths.replace(id, with: WindowID(2))
    #expect(widths.window(WindowID(2)) == TiledWindow(WindowID(2), maxWidth: 400))
    #expect(widths.window(id) == TiledWindow(id))
  }

  @Test func aReportOutsideALimitContradictsIt() {
    var widths = LearnedWidths()
    _ = learnNarrower(&widths)
    #expect(isContradicted(widths, width: 500, in: area))
    #expect(!isContradicted(widths, width: 400, in: area))
  }

  /// A limit is kept in thousandths of the area it was learned on: on an area of another width,
  /// the window's own width is another number of thousandths, which says nothing of the limit.
  @Test func aReportOnAnAreaOfAnotherWidthContradictsNothing() {
    var widths = LearnedWidths()
    _ = learnNarrower(&widths)
    #expect(!isContradicted(widths, width: 400, in: CGRect(x: 0, y: 0, width: 800, height: 600)))
  }

  /// On an area of another width a limit is learned anew, so one in the old area's thousandths
  /// doesn't stay.
  @Test func aPlacementOnAnAreaOfAnotherWidthDropsTheOldLimits() {
    var widths = LearnedWidths()
    _ = learnNarrower(&widths)
    let wider = CGRect(x: 0, y: 0, width: 2000, height: 600)
    let learned = widths.learn(
      id, asked: CGRect(x: 0, y: 0, width: 800, height: 600),
      landed: CGRect(x: 0, y: 0, width: 800, height: 600), in: wider, gaps: LayoutGaps())
    #expect(learned)
    #expect(widths.window(id) == TiledWindow(id))
    #expect(learnNarrower(&widths, in: wider))
    #expect(widths.window(id) == TiledWindow(id, maxWidth: 200))
  }

  /// At a display's edge macOS cuts the size itself.
  @Test func aFrameAskedForPastTheAreaTeachesNothing() {
    var widths = LearnedWidths()
    let learned = widths.learn(
      id, asked: CGRect(x: 700, y: 0, width: 500, height: 600),
      landed: CGRect(x: 700, y: 0, width: 300, height: 600), in: area, gaps: LayoutGaps())
    #expect(!learned)
    #expect(widths.window(id) == TiledWindow(id))
  }

  /// A parked frame teaches nothing on any area, so it doesn't drop limits learned on another.
  @Test func aParkedPlacementOnAnAreaOfAnotherWidthChangesNothing() {
    var widths = LearnedWidths()
    _ = learnNarrower(&widths)
    let wider = CGRect(x: 0, y: 0, width: 2000, height: 600)
    let learned = widths.learn(
      id, asked: CGRect(x: 2100, y: 0, width: 800, height: 600),
      landed: CGRect(x: 2100, y: 0, width: 800, height: 600), in: wider, gaps: LayoutGaps())
    #expect(!learned)
    #expect(widths.window(id) == TiledWindow(id, maxWidth: 400))
  }
}
