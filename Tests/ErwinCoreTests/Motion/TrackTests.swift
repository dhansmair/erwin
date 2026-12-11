import CoreGraphics
import Testing

@testable import ErwinCore

@Suite("Track")
struct TrackTests {
  private let track = Track(
    id: WindowID(1), start: .zero, end: CGPoint(x: 100, y: 0),
    sizes: Track.Sizes(
      start: CGSize(width: 100, height: 300), end: CGSize(width: 201, height: 600)))

  @Test func theSizeGoesFromStartToEndInStepWithThePosition() {
    #expect(track.size(at: 0, easing: Easing.linear) == CGSize(width: 100, height: 300))
    #expect(track.size(at: 0.5, easing: Easing.linear) == CGSize(width: 151, height: 450))
    #expect(track.size(at: 1, easing: Easing.linear) == CGSize(width: 201, height: 600))
  }

  @Test func aWindowWithoutSizesKeepsItsOwn() {
    let move = Track(id: WindowID(1), start: .zero, end: CGPoint(x: 100, y: 0))
    #expect(move.size(at: 0.5, easing: Easing.linear) == nil)
  }

  @Test(arguments: [(0.0, 0.0), (0.2, 0.0), (0.6, 50.0), (1.0, 100.0)])
  func aWindowWithASpanMovesOnlyWithinIt(progress: Double, along: CGFloat) {
    let move = Track(id: WindowID(1), start: .zero, end: CGPoint(x: 100, y: 0), span: 0.2...1)
    #expect(move.position(at: progress, easing: Easing.linear).x == along)
  }

  @Test func easingOutTheWindowIsFurtherAlongEarly() {
    let path = (start: CGPoint.zero, end: CGPoint(x: 100, y: 0))
    let out = Track(id: WindowID(1), start: path.start, end: path.end, pace: .easeOut)
    let inOut = Track(id: WindowID(1), start: path.start, end: path.end)
    #expect(out.position(at: 0.25).x > inOut.position(at: 0.25).x)
    #expect(out.position(at: 1) == inOut.position(at: 1))
  }

  @Test func theSizeFollowsThePace() {
    let sizes = Track.Sizes(
      start: CGSize(width: 100, height: 100), end: CGSize(width: 200, height: 100))
    let move = Track(id: WindowID(1), start: .zero, end: .zero, sizes: sizes, pace: .easeOut)
    #expect(move.size(at: 0.25) == move.size(at: 0.25, easing: Easing.easeOut))
  }

  @Test func startingElsewhereKeepsTheEndAndTheTiming() {
    let move = Track(
      id: WindowID(1), start: .zero, end: CGPoint(x: 100, y: 0), span: 0...0.6, pace: .easeOut)
    let frame = CGRect(x: 40, y: 10, width: 300, height: 200)
    let taken = move.starting(from: frame, endingAt: frame.size)
    #expect(taken.start == frame.origin)
    #expect(taken.end == move.end)
    #expect(taken.span == move.span)
    #expect(taken.pace == move.pace)
    #expect(taken.sizes == nil)
  }

  @Test func startingElsewhereAtAnotherSizeResizesOnTheWay() {
    let move = Track(id: WindowID(1), start: .zero, end: CGPoint(x: 100, y: 0))
    let frame = CGRect(x: 40, y: 10, width: 300, height: 200)
    let slot = CGSize(width: 400, height: 500)
    #expect(
      move.starting(from: frame, endingAt: slot).sizes
        == Track.Sizes(start: frame.size, end: slot))
  }
}
