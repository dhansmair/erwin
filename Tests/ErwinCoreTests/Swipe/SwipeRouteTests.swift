import Testing

@testable import ErwinCore

@Suite("SwipeRoute")
struct SwipeRouteTests {
  @Test(arguments: [
    // The way, the axis, whether the layout scrolls: what the swipe moves.
    (SwipeRoute.Way.sideways, WorkspaceAxis.horizontal, false, SwipeRoute.workspaces),
    (.sideways, .horizontal, true, .view),
    (.sideways, .vertical, true, .view),
    (.sideways, .vertical, false, .nothing),
    (.vertical, .horizontal, false, .overview),
    (.vertical, .horizontal, true, .overview),
    (.vertical, .vertical, false, .workspaces),
    (.vertical, .vertical, true, .workspaces),
  ])
  func aSwipeMovesWhatLiesAlongItsWay(
    way: SwipeRoute.Way, axis: WorkspaceAxis, scrolls: Bool, route: SwipeRoute
  ) {
    #expect(SwipeRoute(way, axis: axis, scrolls: scrolls) == route)
  }
}
