import CoreGraphics
import Testing

@testable import ErwinCore

/// On an area 1000 points wide without gaps, a thousandth of the view is a point.
@Suite("Learned widths")
struct LearnedWidthsTests {
  private let area = CGRect(x: 0, y: 0, width: 1000, height: 600)
  private let id = WindowID(1)

  private func learnNarrower(_ widths: inout LearnedWidths) -> Bool {
    widths.learn(
      id, asked: CGRect(x: 0, y: 0, width: 500, height: 600),
      landed: CGRect(x: 0, y: 0, width: 400, height: 600), in: area, gaps: LayoutGaps())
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
    widths.reset(id)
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
}
