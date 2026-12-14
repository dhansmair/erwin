import Testing

@testable import ErwinCore

@Suite("OverviewMotion")
struct OverviewMotionTests {
  private let whole = Duration.milliseconds(300)

  @Test func theWholeWayTakesTheWholeDuration() {
    let opening = OverviewMotion(from: 0, to: 1, wholeDuration: whole)
    #expect(opening.duration == whole)
    #expect(opening.share(after: .zero) == 0)
    #expect(opening.share(after: whole) == 1)
    #expect(opening.isFinished(after: whole))
    #expect(!opening.isFinished(after: .milliseconds(299)))
  }

  @Test func partOfTheWayTakesItsShare() {
    let closing = OverviewMotion(from: 0.5, to: 0, wholeDuration: whole)
    #expect(closing.duration == .milliseconds(150))
    #expect(closing.share(after: .zero) == 0)
    #expect(closing.share(after: .milliseconds(150)) == 1)
  }

  @Test func fromRestItStartsSlowAndSlowsToAStop() {
    let opening = OverviewMotion(from: 0, to: 1, wholeDuration: whole)
    #expect(opening.share(after: .milliseconds(30)) < 0.01)
    #expect(opening.share(after: .milliseconds(150)) == 0.5)
    #expect(1 - opening.share(after: .milliseconds(270)) < 0.01)
  }

  /// Going on from a swipe, which is already moving.
  @Test func goingOnItStartsFastAndSlowsToAStop() {
    let settle = OverviewMotion(from: 0, to: 1, wholeDuration: whole, curve: .easeOut)
    #expect(settle.share(after: .milliseconds(30)) > 0.1)
    #expect(1 - settle.share(after: .milliseconds(270)) < 0.1)
  }

  @Test func aLaterStartKeepsTheCurve() {
    let settle = OverviewMotion(from: 1, to: 1, wholeDuration: whole, curve: .easeOut)
    #expect(settle.starting(at: 0).curve == .easeOut)
  }

  @Test func goingNowhereEndsAtOnce() {
    let still = OverviewMotion(from: 1, to: 1, wholeDuration: whole)
    #expect(still.isFinished(after: .zero))
    #expect(still.share(after: .zero) == 1)
  }

  @Test func startingFurtherBackItTakesItsShareFromThere() {
    let settle = OverviewMotion(from: 0.8, to: 1, wholeDuration: whole).starting(at: 0.6)
    #expect(settle.start == 0.6)
    #expect(settle.end == 1)
    #expect(abs(settle.duration / .milliseconds(120) - 1) < 1e-9)
  }

  @Test func fingersLiftedAtTheEndBeforeAnythingWasDrawnItStillMoves() {
    let settle = OverviewMotion(from: 1, to: 1, wholeDuration: whole).starting(at: 0)
    #expect(settle.duration == whole)
    #expect(settle.start == 0)
    #expect(settle.share(after: .zero) == 0)
  }

  @Test func startingFurtherBackKeepsALongerMinimum() {
    let back = OverviewMotion(
      from: 0.9, to: 1, wholeDuration: whole, minimumDuration: .milliseconds(180)
    ).starting(at: 0.5)
    #expect(back.duration == .milliseconds(180))
  }

  @Test func pastTheEndItStaysThere() {
    #expect(OverviewMotion(from: 1, to: 0, wholeDuration: whole).share(after: .seconds(1)) == 1)
  }

  @Test func aShortMoveTakesAtLeastTheMinimum() {
    let back = OverviewMotion(
      from: 0.1, to: 0, wholeDuration: whole, minimumDuration: .milliseconds(180))
    #expect(back.duration == .milliseconds(180))
    let still = OverviewMotion(from: 0, to: 0, wholeDuration: whole, minimumDuration: .seconds(1))
    #expect(still.duration == .zero, "going nowhere still ends at once")
  }
}
