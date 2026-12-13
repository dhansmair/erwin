import Testing

@testable import ErwinCore

@Suite("SwipeRoute")
struct SwipeRouteTests {
  @Test(arguments: [
    // The way, the axis: what the swipe moves.
    (SwipeRoute.Way.sideways(scrolls: false), WorkspaceAxis.horizontal, SwipeRoute.workspaces),
    (.sideways(scrolls: true), .horizontal, .view),
    (.sideways(scrolls: true), .vertical, .view),
    (.sideways(scrolls: false), .vertical, .nothing),
    (.vertical, .horizontal, .overview),
    (.vertical, .vertical, .workspaces),
  ])
  func aSwipeMovesWhatLiesAlongItsWay(way: SwipeRoute.Way, axis: WorkspaceAxis, route: SwipeRoute) {
    #expect(SwipeRoute(way, axis: axis) == route)
  }

  @Test(arguments: [
    // The way, the axis: what the swipe moves while the overview is shown.
    (
      SwipeRoute.Way.sideways(scrolls: false), WorkspaceAxis.horizontal,
      SwipeRoute.overviewWorkspaces
    ),
    (.sideways(scrolls: true), .horizontal, .overviewWorkspaces),
    (.vertical, .horizontal, .overview),
    (.vertical, .vertical, .overviewWorkspaces),
    (.sideways(scrolls: false), .vertical, .nothing),
    (.sideways(scrolls: true), .vertical, .overviewView),
  ])
  func inTheOverviewASwipeAlongTheWorkspacesMovesTheBorderAndAcrossThemScrollsAView(
    way: SwipeRoute.Way, axis: WorkspaceAxis, route: SwipeRoute
  ) {
    #expect(SwipeRoute(way, axis: axis, isShowingOverview: true) == route)
  }
}
