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
  private func setUp(
    _ config: Config = Config(), canSlidePictures: Bool = false
  ) -> (SwipeController, Model) {
    var registry = WindowRegistry()
    registry.replaceAll([makeWindow(id: 1, isFocused: true)])
    var model = Model(rows: DisplayRows(keys: [Self.display.key], configured: [[1, 2, 3]]))
    model.rows.focused.current.append(WindowID(1))
    model.bookkeeping.seen = [WindowID(1)]
    var context = ControllerContext(registry: registry, displays: [Self.display], config: config)
    context.canSlidePictures = canSlidePictures
    return (SwipeController(context: context), model)
  }

  /// A sideways swipe at the middle of the display, as the manager begins it.
  private func start(_ controller: SwipeController, _ model: inout Model) -> SwipeStart? {
    guard
      let route = controller.route(
        .sideways, at: Self.middle, isShowingOverview: false, model: model)
    else {
      return nil
    }
    return controller.begin(route, at: Self.middle, model: &model).start
  }

  /// The windows' swipe, if that is what began.
  private func begin(_ controller: SwipeController, _ model: inout Model) -> SwipeSession? {
    if case .windows(let session) = start(controller, &model) { session } else { nil }
  }

  private static var pictures: Config {
    var config = Config()
    config.slides.mode = .pictures
    return config
  }

  @Test func withPicturesASwipeOnARowMovesTheirPictures() throws {
    var (controller, model) = setUp(Self.pictures, canSlidePictures: true)
    guard case .pictures(let swipe) = start(controller, &model) else {
      Issue.record("expected a swipe with pictures")
      return
    }
    #expect(swipe.next.plan.target == 1)
    #expect(swipe.prev.plan.target == 2)
  }

  @Test func withoutThePermissionTheWindowsSwipe() {
    var (controller, model) = setUp(Self.pictures, canSlidePictures: false)
    #expect(begin(controller, &model) != nil)
  }

  @Test func aSwipeWithPicturesPastHalfwaySwitchesAndFocuses() throws {
    var (controller, model) = setUp(Self.pictures, canSlidePictures: true)
    guard case .pictures(var swipe) = start(controller, &model) else {
      Issue.record("expected a swipe with pictures")
      return
    }
    swipe.move(travel: -0.25, distance: Config().gestures.swipeDistance)
    let (ending, effects) = controller.end(swipe, velocity: 0, model: &model)
    #expect(ending.target == 1)
    #expect(model.rows.focused.currentIndex == 1)
    #expect(effects == [.focusCurrentWorkspace])
  }

  @Test func aSwipeWithPicturesThatGoesBackStays() throws {
    var (controller, model) = setUp(Self.pictures, canSlidePictures: true)
    guard case .pictures(let swipe) = start(controller, &model) else {
      Issue.record("expected a swipe with pictures")
      return
    }
    let (ending, effects) = controller.end(swipe, velocity: 0, model: &model)
    #expect(ending.target == nil)
    #expect(model.rows.focused.currentIndex == 0)
    #expect(effects.isEmpty)
  }

  @Test func aSwipeOnARowMovesItsNeighbours() {
    var (controller, model) = setUp()
    let session = begin(controller, &model)
    guard case .workspaceRow = session?.target else {
      Issue.record("expected a swipe along the row, got \(String(describing: session?.target))")
      return
    }
  }

  @Test func noSwipeWhileItsGestureIsBoundToNothing() {
    var config = Config()
    config.gestures.bindings = GestureBindings(workspaces: [], scroll: [])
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

  @Test func theOverviewsGestureIsTheOverviewsWhateverElseIsBound() {
    var config = Config()
    config.gestures.bindings = GestureBindings(workspaces: [], scroll: [], overview: [.swipe3])
    let (controller, model) = setUp(config)
    #expect(
      controller.route(
        .upAndDown, at: Self.middle, isShowingOverview: false, model: model) == .overview)
  }

  @Test func aSwipeUpOrDownSwitchesWorkspacesWhenTheyLieOneAboveTheOther() {
    var config = Config()
    config.workspaces.axis = .vertical
    let (controller, model) = setUp(config)
    #expect(
      controller.route(
        .upAndDown, at: Self.middle, isShowingOverview: false, model: model) == .workspaces)
    #expect(
      controller.route(
        .sideways, at: Self.middle, isShowingOverview: false, model: model) == nil)
  }

  @Test func aSwipeAcrossAScrollingLayoutScrollsItOnEitherAxis() {
    for axis in WorkspaceAxis.allCases {
      var config = Config()
      config.workspaces.axis = axis
      let (controller, setUpModel) = setUp(config)
      var model = setUpModel
      model.rows.focused.current.layout = .strip
      #expect(
        controller.route(
          .sideways, at: Self.middle, isShowingOverview: false, model: model) == .view)
    }
  }

  @Test func noRouteWithoutAWorkspaceToGoTo() {
    var config = Config()
    config.gestures.bindings = GestureBindings(overview: [.swipe3])
    var (controller, model) = setUp(config)
    model.rows = DisplayRows(keys: [Self.display.key], configured: [[1]])
    #expect(
      controller.route(
        .sideways, at: Self.middle, isShowingOverview: false, model: model) == nil)
    #expect(
      controller.route(
        .upAndDown, at: Self.middle, isShowingOverview: false, model: model) == .overview)
  }

  @Test func noRouteOffTheDisplays() {
    let (controller, model) = setUp()
    #expect(
      controller.route(
        .sideways, at: CGPoint(x: 5000, y: 5000), isShowingOverview: false, model: model)
        == nil)
  }
}
