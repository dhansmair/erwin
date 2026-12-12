import Testing

@testable import ErwinCore

/// Four workspaces, the second current; 0.3 trackpad widths move the highlight one card.
@Suite("OverviewRowSwipe")
struct OverviewRowSwipeTests {
  private let distance = 0.3

  private func swipe(offset: Double) -> OverviewRowSwipe {
    var swipe = OverviewRowSwipe(display: DisplayKey("laptop"), start: 1, count: 4)
    swipe.move(offset: offset, distance: distance)
    return swipe
  }

  @Test(arguments: [(-0.15, 1.5), (0.15, 0.5), (-0.6, 3.0), (0.0, 1.0)])
  func theHighlightFollowsTheFingers(_ offset: Double, _ position: Double) {
    #expect(abs(swipe(offset: offset).position - position) < 1e-9)
  }

  @Test(arguments: [(-0.9, 4.0), (0.6, -1.0)])
  func pastEitherEndItGoesOnWithoutGiving(_ offset: Double, _ position: Double) {
    #expect(abs(swipe(offset: offset).position - position) < 1e-9)
  }

  @Test(arguments: [
    // The nearest card; a flick goes on to the next one its way, one card further at most.
    (-0.2, 0.0, 2), (-0.05, 0.0, 1), (-0.05, -1.0, 2), (0.05, 1.0, 0), (-0.6, 0.0, 3),
    // Round past the last to the first, and before the first to the last.
    (-0.9, 0.0, 0), (-0.65, -1.0, 0), (0.6, 0.0, 3), (0.35, 1.0, 3), (-2.4, 0.0, 1),
  ])
  func onReleaseItSettlesOnACard(_ offset: Double, _ velocity: Double, _ card: Int) {
    #expect(swipe(offset: offset).end(velocity: velocity, distance: distance) == card)
  }

  /// On the vertical axis fingers going up, which the trackpad counts positive, bring in the next
  /// workspace, and it goes round as it does sideways.
  @Test(arguments: [(0.15, 1.5), (-0.15, 0.5), (0.9, 4.0)])
  func onTheVerticalAxisFingersUpMoveToTheNextCard(_ offset: Double, _ position: Double) {
    var swipe = OverviewRowSwipe(display: DisplayKey("laptop"), start: 1, count: 4, axis: .vertical)
    swipe.move(offset: offset, distance: distance)
    #expect(abs(swipe.position - position) < 1e-9)
  }

  @Test(arguments: [(0.2, 0.0, 2), (0.05, 1.0, 2), (-0.05, -1.0, 0), (0.9, 0.0, 0)])
  func onTheVerticalAxisItSettlesTheWayTheFingersWent(
    _ offset: Double, _ velocity: Double, _ card: Int
  ) {
    var swipe = OverviewRowSwipe(display: DisplayKey("laptop"), start: 1, count: 4, axis: .vertical)
    swipe.move(offset: offset, distance: distance)
    #expect(swipe.end(velocity: velocity, distance: distance) == card)
  }
}
