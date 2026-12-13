import Testing

@testable import ErwinCore

@Suite("WorkspaceStepSwipe")
struct WorkspaceStepSwipeTests {
  /// Half a trackpad height brings in the next workspace, as the sideways swipe's distance does;
  /// fingers going up, towards the next, travel negative (`SwipeUpdate`).
  private let distance = 0.5

  private func end(travel: Double, velocity: Double = 0) -> ScrollDirection? {
    var swipe = WorkspaceStepSwipe()
    swipe.move(travel: travel)
    return swipe.end(velocity: velocity, distance: distance)
  }

  @Test func towardsTheNextBeyondHalfWayBringsInTheNextWorkspace() {
    #expect(end(travel: -0.3) == .next)
  }

  @Test func towardsThePreviousBeyondHalfWayBringsInThePreviousWorkspace() {
    #expect(end(travel: 0.3) == .prev)
  }

  @Test(arguments: [0.0, 0.2, -0.2])
  func lessThanHalfWayStaysPut(travel: Double) {
    #expect(end(travel: travel) == nil)
  }

  @Test func aFlickGoesOnTheWayItWasGoing() {
    #expect(end(travel: -0.1, velocity: -1) == .next)
    #expect(end(travel: 0.1, velocity: 1) == .prev)
  }

  @Test func aSwipeBackPastItsStartBringsInTheOtherNeighbour() {
    var swipe = WorkspaceStepSwipe()
    swipe.move(travel: -0.4)
    swipe.move(travel: 0.4)
    #expect(swipe.end(velocity: 0, distance: distance) == .prev)
  }

  @Test func aLongSwipeStillGoesOnlyToTheNeighbour() {
    #expect(end(travel: -3) == .next)
    #expect(end(travel: 3, velocity: 5) == .prev)
  }
}
