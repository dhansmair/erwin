import Testing

@testable import ErwinCore

@Suite("SwipeRoute")
struct SwipeRouteTests {
  private static let sideways = SwipeGesture(fingers: 3, direction: .horizontal)
  private static let upAndDown = SwipeGesture(fingers: 3, direction: .vertical)

  private static func route(
    _ gesture: SwipeGesture, axis: WorkspaceAxis, scrolls: Bool = false,
    bindings: GestureBindings = GestureBindings(), isShowingOverview: Bool = false
  ) -> SwipeRoute {
    SwipeRoute(
      gesture, bindings: bindings, axis: axis, scrolls: scrolls,
      isShowingOverview: isShowingOverview)
  }

  @Test(arguments: [
    // The gesture, the axis, whether the workspace scrolls: what the default bindings move.
    (sideways, WorkspaceAxis.horizontal, false, SwipeRoute.workspaces),
    (sideways, .horizontal, true, .view),
    (sideways, .vertical, true, .view),
    (sideways, .vertical, false, .nothing),
    (upAndDown, .horizontal, false, .nothing),
    (upAndDown, .vertical, false, .workspaces),
    (upAndDown, .vertical, true, .workspaces),
  ])
  func aSwipeMovesWhatItsGestureIsBoundTo(
    gesture: SwipeGesture, axis: WorkspaceAxis, scrolls: Bool, route: SwipeRoute
  ) {
    #expect(Self.route(gesture, axis: axis, scrolls: scrolls) == route)
  }

  @Test(arguments: [
    // The gesture, the axis, whether the bordered card scrolls: what the default bindings move
    // while the overview is shown.
    (sideways, WorkspaceAxis.horizontal, false, SwipeRoute.overviewWorkspaces),
    (sideways, .horizontal, true, .overviewWorkspaces),
    (upAndDown, .vertical, false, .overviewWorkspaces),
    (sideways, .vertical, false, .nothing),
    (sideways, .vertical, true, .overviewView),
    (upAndDown, .horizontal, false, .nothing),
  ])
  func inTheOverviewTheWorkspacesGestureMovesTheBorderAndTheScrollGestureAView(
    gesture: SwipeGesture, axis: WorkspaceAxis, scrolls: Bool, route: SwipeRoute
  ) {
    #expect(Self.route(gesture, axis: axis, scrolls: scrolls, isShowingOverview: true) == route)
  }

  @Test(arguments: [false, true])
  func theOverviewsGestureIsTheOverviewsInAndOutOfIt(isShowingOverview: Bool) {
    let bindings = GestureBindings(overview: [.swipe3])
    #expect(
      Self.route(
        Self.upAndDown, axis: .horizontal, bindings: bindings, isShowingOverview: isShowingOverview)
        == .overview)
  }

  @Test func aScrollBoundAcrossTheStripScrollsIt() throws {
    let bindings = GestureBindings(scroll: [
      try #require(GestureBinding(rawValue: "swipe-3-vertical"))
    ])
    #expect(
      Self.route(Self.upAndDown, axis: .horizontal, scrolls: true, bindings: bindings) == .view)
    #expect(
      Self.route(Self.sideways, axis: .horizontal, scrolls: true, bindings: bindings) == .workspaces
    )
  }

  @Test func aGestureBoundToNothingMovesNothing() {
    let bindings = GestureBindings(workspaces: [], scroll: [])
    #expect(
      Self.route(Self.sideways, axis: .horizontal, scrolls: true, bindings: bindings) == .nothing)
  }
}
