import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// The overview decided on its own: the model in, effects out, nothing shown.
@Suite("OverviewController")
struct OverviewControllerTests {
  private static let display = DisplayInfo(
    id: 1, frame: CGRect(x: 0, y: 0, width: 1000, height: 600),
    visibleFrame: CGRect(x: 0, y: 25, width: 1000, height: 575))

  private static func ids(_ values: UInt32...) -> [WindowID] { values.map(WindowID.init) }

  /// Windows 1 and 2 on workspace 1, window 3 on workspace 2.
  private func setUp(config: Config = Config()) -> (OverviewController, Model) {
    var registry = WindowRegistry()
    registry.replaceAll((1...3).map { makeWindow(id: $0, isFocused: $0 == 1) })
    var rows = DisplayRows(keys: [Self.display.key], configured: [[1, 2]])
    rows[0][0].sync(eligible: Self.ids(1, 2))
    rows[0][1].sync(eligible: Self.ids(3))
    let context = ControllerContext(registry: registry, displays: [Self.display], config: config)
    return (OverviewController(context: context), Model(rows: rows))
  }

  @Test(arguments: [
    (OverviewMode.show, false, OverviewController.Action.show),
    (.toggle, false, .show),
    (.hide, true, .hide),
    (.toggle, true, .hide),
  ])
  func aModeShowsOrHides(mode: OverviewMode, isShown: Bool, action: OverviewController.Action)
    throws
  {
    #expect(try setUp().0.action(for: mode, isShown: isShown) == action)
  }

  @Test(arguments: [true, false])
  func showDuringASwipeSettlesItShown(isOpening: Bool) throws {
    let swipe = OverviewSwipe(isOpening: isOpening)
    let controller = setUp().0
    #expect(try controller.action(for: .show, isShown: true, swipe: swipe) == .settleShown(swipe))
    #expect(try controller.action(for: .hide, isShown: true, swipe: swipe) == .hide)
    #expect(try controller.action(for: .toggle, isShown: true, swipe: swipe) == .hide)
  }

  @Test func showingWhatIsShownOrHidingWhatIsntIsRefused() {
    let controller = setUp().0
    #expect(throws: Refusal.message("the overview is already shown")) {
      try controller.action(for: .show, isShown: true)
    }
    #expect(throws: Refusal.message("the overview isn't shown")) {
      try controller.action(for: .hide, isShown: false)
    }
  }

  @Test func itShowsTheRowsInTheConfiguredStyle() throws {
    var config = Config()
    config.overview.shrink = 0.7
    config.animations.overview = 0
    let (controller, model) = setUp(config: config)

    let effects = controller.show(model: model, canTakePictures: true, stackingOrder: []).effects

    guard case .showOverview(let scene) = try #require(effects.first) else {
      Issue.record("not shown: \(effects)")
      return
    }
    #expect(effects.count == 1)
    #expect(scene.style == OverviewStyle(config))
    #expect(scene.rows.first?.cards.map { $0.windows.map(\.id) } == [Self.ids(1, 2), Self.ids(3)])
  }

  @Test func hidingGivesTheCurrentWorkspaceTheKeysBack() {
    #expect(setUp().0.hide().effects == [.hideOverview(into: nil), .focusCurrentWorkspace])
  }

  @Test func aPickOfAWorkspaceThatIsntThereGivesTheCurrentOneTheKeys() {
    var (controller, model) = setUp()
    #expect(controller.pick(9, model: &model).effects == [.focusCurrentWorkspace])
  }
}
