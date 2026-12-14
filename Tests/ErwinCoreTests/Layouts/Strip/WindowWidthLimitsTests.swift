import CoreGraphics
import Testing

@testable import ErwinCore

/// On an area 1000 points wide without gaps, a thousandth of the view is a point.
@Suite("Window width limits")
struct WindowWidthLimitsTests {
  private let area = CGRect(x: 0, y: 0, width: 1000, height: 600)
  private let window = WindowID(1)

  private func learnNarrower(_ limits: inout WindowWidthLimits) -> Bool {
    limits.learn(
      window, asked: CGRect(x: 0, y: 0, width: 500, height: 600),
      landed: CGRect(x: 0, y: 0, width: 400, height: 600), in: area, gaps: LayoutGaps())
  }

  @Test func learnsFromAPlacement() {
    var limits = WindowWidthLimits()
    #expect(learnNarrower(&limits))
    #expect(limits.limits(of: window) == WidthLimits(maximum: 400))
    #expect(!learnNarrower(&limits), "nothing new the second time")
  }

  /// An app that reported a size it then didn't keep would teach the same mistake again.
  @Test func aDistrustedWindowTeachesNothing() {
    var limits = WindowWidthLimits()
    limits.distrust(window)
    limits.reset(window)
    #expect(!learnNarrower(&limits))
    #expect(limits.limits(of: window) == WidthLimits())
  }

  @Test func aWindowThatLeftIsTrustedAgain() {
    var limits = WindowWidthLimits()
    limits.distrust(window)
    limits.forget(window)
    #expect(learnNarrower(&limits))
  }

  @Test func distrustFollowsTheWindowToAnotherWorkspace() {
    var other = WindowWidthLimits()
    other.distrust(window)
    var limits = WindowWidthLimits()
    limits.adopt(window, from: other)
    #expect(!learnNarrower(&limits))
  }
}
