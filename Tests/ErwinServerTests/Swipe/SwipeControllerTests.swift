import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

@Suite("SwipeController")
struct SwipeControllerTests {
  private static let display = DisplayInfo(
    id: 1, frame: CGRect(x: 0, y: 0, width: 1000, height: 600),
    visibleFrame: CGRect(x: 0, y: 0, width: 1000, height: 600))
  private static let middle = CGPoint(x: 500, y: 300)

  /// Window 1 on workspace 1 of 3.
  private func setUp(_ config: Config = Config()) -> (SwipeController, Model) {
    var registry = WindowRegistry()
    registry.replaceAll([makeWindow(id: 1, isFocused: true)])
    var model = Model(rows: DisplayRows(keys: [Self.display.key], configured: [[1, 2, 3]]))
    model.rows.focused.current.append(WindowID(1))
    model.bookkeeping.seen = [WindowID(1)]
    let context = ControllerContext(registry: registry, displays: [Self.display], config: config)
    return (SwipeController(context: context), model)
  }

  /// A sideways swipe at the middle of the display, as the manager begins it.
  private func begin(_ controller: SwipeController, _ model: inout Model) -> SwipeSession? {
    guard let route = controller.route(vertical: false, at: Self.middle, model: model) else {
      return nil
    }
    return controller.begin(route, at: Self.middle, model: &model).session
  }

  @Test func aSwipeOnARowMovesItsNeighbours() {
    var (controller, model) = setUp()
    let session = begin(controller, &model)
    guard case .workspaceRow = session?.target else {
      Issue.record("expected a swipe along the row, got \(String(describing: session?.target))")
      return
    }
  }

  @Test func noSwipeWhileSwipingIsOff() {
    var config = Config()
    config.gestures.swipe = false
    var (controller, model) = setUp(config)
    #expect(begin(controller, &model) == nil)
  }

  @Test func aFlickSettlesOnTheNextWorkspaceAndFocusesIt() throws {
    var (controller, model) = setUp()
    var session = try #require(begin(controller, &model))
    session.move(travel: -0.1, distance: Config().gestures.swipeDistance)
    let effects = controller.end(session, velocity: -10, model: &model)
    #expect(model.rows.focused.currentIndex == 1)
    #expect(effects.last == .focusCurrentWorkspace)
  }

  @Test func aSwipeUpOrDownIsTheOverviewsWhateverSwipingSays() {
    var config = Config()
    config.gestures.swipe = false
    let (controller, model) = setUp(config)
    #expect(controller.route(vertical: true, at: Self.middle, model: model) == .overview)
  }

  @Test func aSwipeUpOrDownSwitchesWorkspacesWhenTheyLieOneAboveTheOther() {
    var config = Config()
    config.workspaces.axis = .vertical
    let (controller, model) = setUp(config)
    #expect(controller.route(vertical: true, at: Self.middle, model: model) == .workspaces)
    #expect(controller.route(vertical: false, at: Self.middle, model: model) == nil)
  }

  @Test func aSwipeAcrossAScrollingLayoutScrollsItOnEitherAxis() {
    for axis in WorkspaceAxis.allCases {
      var config = Config()
      config.workspaces.axis = axis
      let (controller, setUpModel) = setUp(config)
      var model = setUpModel
      model.rows.focused.current.layout = .strip
      #expect(controller.route(vertical: false, at: Self.middle, model: model) == .view)
    }
  }

  @Test func noRouteWithoutAWorkspaceToGoTo() {
    var (controller, model) = setUp()
    model.rows = DisplayRows(keys: [Self.display.key], configured: [[1]])
    #expect(controller.route(vertical: false, at: Self.middle, model: model) == nil)
    #expect(controller.route(vertical: true, at: Self.middle, model: model) == .overview)
  }

  @Test func noRouteOffTheDisplays() {
    let (controller, model) = setUp()
    #expect(controller.route(vertical: false, at: CGPoint(x: 5000, y: 5000), model: model) == nil)
  }
}
