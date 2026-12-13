import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinProtocol
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// A swipe up opens the overview and one down closes it, following the fingers
/// (`Scenario.overview`).
@Suite("Overview swipe")
@MainActor
struct OverviewSwipeScenarios {
  /// The overview's swipe turned on (`gestures.overview`), as it is off by default.
  private static var swiping: Config {
    var config = Config()
    config.gestures.bindings[.overview] = [.swipe3]
    return config
  }

  private func makeScenario(config: Config = Config()) async -> Scenario {
    await Scenario.overview(config: config)
  }

  @Test func theSwipeIsOffByDefault() async {
    let scenario = await makeScenario()

    await scenario.swipe(.upward)

    #expect(scenario.overview.prepared.isEmpty)
    #expect(!scenario.overview.isShown)
  }

  @Test func aSwipeUpShowsItAndASwipeDownHidesIt() async {
    let scenario = await makeScenario(config: Self.swiping)

    await scenario.swipe(.upward)
    #expect(scenario.overview.isShown)
    await scenario.swipe(.upward)
    #expect(scenario.overview.prepared.count == 1, "already shown")
    await scenario.swipe(.downward)

    #expect(!scenario.overview.isShown)
    #expect(scenario.focused == 1)
  }

  /// The overview follows the fingers: a quarter of the way up is a quarter open.
  @Test func itFollowsTheFingers() async throws {
    let scenario = await makeScenario(config: Self.swiping)

    await scenario.beginSwipe(.upward)
    scenario.pointer.swipe(.verticalMoved(travel: 0.0625))
    await scenario.runUntilQuiet()

    #expect(scenario.overview.prepared.count == 1, "it gets ready as the swipe begins")
    #expect(try #require(scenario.overview.tracked.last) == 0.25)
    #expect(!scenario.overview.isShown)
  }

  @Test(arguments: [
    // Past halfway it opens; short of it, it falls back; a flick opens it from anywhere.
    (0.15, 0.0, true), (0.1, 0.0, false), (0.03, 1.0, true),
  ])
  func onReleaseASwipeUpOpensItOrFallsBack(
    _ travel: Double, _ velocity: Double, _ isShown: Bool
  ) async throws {
    let scenario = await makeScenario(config: Self.swiping)

    await scenario.swipe(.upward, travel: travel, velocity: velocity)

    let settle = try #require(scenario.overview.settled.last)
    #expect(settle.end == (isShown ? 1 : 0))
    #expect(scenario.overview.isShown == isShown)
    #expect(
      await scenario.command("overview hide")
        == (isShown ? .message("overview hidden") : .message("the overview isn't shown")))
  }

  /// The pointer resting on another workspace's card since the overview opened doesn't take the
  /// swipe there: it closes into the current workspace. A clear move would
  /// (`OverviewSelectScenarios`).
  @Test func aSwipeDownClosesIntoTheCurrentWorkspaceWhereThePointerRests() async throws {
    let scenario = await makeScenario(config: Self.swiping)
    await scenario.beginSwipe(.upward)
    let card = try #require(scenario.overview.prepared.last?.rows[0].cards[1])
    scenario.pointer.location = CGPoint(x: card.frame.midX, y: card.frame.midY)
    scenario.pointer.swipe(.verticalMoved(travel: Self.swiping.gestures.overviewDistance))
    await scenario.endSwipe()

    await scenario.swipe(.downward)

    #expect(scenario.overview.settled.last?.end == 0)
    #expect(!scenario.overview.isShown)
    #expect(scenario.shown == [1, 5])
    #expect(scenario.focused == 1)
  }

  @Test func aShortSwipeDownLeavesItShown() async throws {
    let scenario = await makeScenario(config: Self.swiping)
    await scenario.swipe(.upward)

    await scenario.swipe(.downward, travel: -0.05)

    #expect(scenario.overview.isShown)
    #expect(scenario.shown == [1, 5])
    #expect(await scenario.command("overview hide") == .message("overview hidden"))
  }

  @Test func aCommandDuringTheSwipeClosesItBackOut() async {
    let scenario = await makeScenario(config: Self.swiping)
    await scenario.beginSwipe(.upward)
    scenario.pointer.swipe(.verticalMoved(travel: 0.1))
    await scenario.runUntilQuiet()

    await scenario.command("workspace focus 2")
    await scenario.endSwipe(velocity: 1)

    #expect(scenario.overview.settled.map(\.end) == [0])
    #expect(!scenario.overview.isShown)
    #expect(scenario.shown == [2, 5])
  }

  /// The overview is on screen until a swipe down settles, so what is done in it counts.
  @Test func escDuringASwipeDownClosesIt() async {
    let scenario = await makeScenario(config: Self.swiping)
    await scenario.swipe(.upward)
    await scenario.beginSwipe(.downward)

    scenario.overview.send(.dismissed)
    await scenario.runUntilQuiet()
    await scenario.endSwipe()

    #expect(scenario.overview.hidden == [nil])
    #expect(!scenario.overview.isShown)
    #expect(scenario.focused == 1)
  }

  @Test func aPickDuringASwipeDownSwitches() async {
    let scenario = await makeScenario(config: Self.swiping)
    await scenario.swipe(.upward)
    await scenario.beginSwipe(.downward)

    scenario.overview.send(.picked(2))
    await scenario.runUntilQuiet()
    await scenario.endSwipe()

    #expect(scenario.overview.hidden == [2])
    #expect(scenario.shown == [2, 5])
    #expect(scenario.focused == 3)
  }

  /// A key bound to `overview toggle` during a swipe down closes it rather than opening it again.
  @Test func toggleDuringASwipeDownHidesIt() async {
    let scenario = await makeScenario(config: Self.swiping)
    await scenario.swipe(.upward)
    await scenario.beginSwipe(.downward)

    #expect(await scenario.command("overview toggle") == .message("overview hidden"))
    await scenario.endSwipe()

    #expect(scenario.overview.hidden == [nil])
    #expect(scenario.overview.shown.isEmpty)
    #expect(!scenario.overview.isShown)
  }

  /// A key bound to `overview show` during a swipe up opens it, though the swipe is short.
  @Test func showDuringASwipeUpOpensIt() async {
    let scenario = await makeScenario(config: Self.swiping)
    await scenario.beginSwipe(.upward)
    scenario.pointer.swipe(.verticalMoved(travel: 0.01))
    await scenario.runUntilQuiet()

    #expect(await scenario.command("overview show") == .message("overview shown"))
    await scenario.endSwipe()

    #expect(scenario.overview.settled.map(\.end) == [1])
    #expect(scenario.overview.isShown)
  }

  @Test func showDuringASwipeDownKeepsItShown() async {
    let scenario = await makeScenario(config: Self.swiping)
    await scenario.swipe(.upward)
    await scenario.beginSwipe(.downward)

    #expect(await scenario.command("overview show") == .message("overview shown"))
    await scenario.endSwipe()

    #expect(scenario.overview.hidden.isEmpty)
    #expect(scenario.overview.isShown)
  }

  @Test func aDragDoesntStartDuringTheSwipe() async {
    let scenario = await makeScenario(config: Self.swiping)
    await scenario.beginSwipe(.upward)

    #expect(scenario.harness.manager.context.allowsDrag == false)
  }

  @Test func aSwipeDownWithoutItDoesNothing() async {
    let scenario = await makeScenario(config: Self.swiping)
    scenario.windowSystem.clearRecordedCalls()

    await scenario.swipe(.downward)

    #expect(scenario.overview.hidden.isEmpty)
    #expect(scenario.windowSystem.focusCalls.isEmpty)
  }

  @Test func withItsSwipeTurnedOffASwipeUpDoesNothing() async {
    var config = Config()
    config.gestures.bindings = GestureBindings(workspaces: [], scroll: [])
    let scenario = await makeScenario(config: config)
    #expect(scenario.pointer.swipeFingers == [], "no swipe is watched")

    await scenario.swipe(.upward)

    #expect(scenario.overview.prepared.isEmpty)
  }

  @Test func withTilingOffASwipeUpDoesNothing() async {
    let scenario = await makeScenario(config: Self.swiping)
    await scenario.command("tiling off")

    await scenario.swipe(.upward)

    #expect(scenario.overview.prepared.isEmpty)
    #expect(scenario.overview.settled.isEmpty)
  }

  /// The swipes are watched for the overview alone; sideways ones switch nothing.
  @Test func withSidewaysSwipesOffASwipeUpStillShowsIt() async {
    var config = Self.swiping
    config.gestures.bindings[.workspaces] = []
    config.gestures.bindings[.scroll] = []
    let scenario = await makeScenario(config: config)
    #expect(scenario.pointer.swipeFingers == [3], "watched for the overview")

    await scenario.swipe(.left)
    #expect(scenario.shown == [1, 5])
    await scenario.swipe(.upward)

    #expect(scenario.overview.isShown)
  }

  /// On the vertical axis the cards make a column: a swipe up brings in the next workspace, as it
  /// does outside the overview, and the overview stays open on it.
  @Test func onTheVerticalAxisASwipeUpMovesTheBorderToTheNextWorkspace() async {
    var config = Config()
    config.workspaces.axis = .vertical
    let scenario = await makeScenario(config: config)
    await scenario.command("overview show")

    await scenario.swipe(.upward, travel: 0.18)

    #expect(scenario.overview.isShown)
    #expect(scenario.shown == [2, 5])
  }

  @Test func onTheVerticalAxisASidewaysSwipeInTheOverviewDoesNothing() async {
    var config = Config()
    config.workspaces.axis = .vertical
    let scenario = await makeScenario(config: config)
    await scenario.command("overview show")

    await scenario.swipe(.left)

    #expect(scenario.overview.isShown)
    #expect(scenario.overview.highlighted.isEmpty)
    #expect(scenario.shown == [1, 5])
  }
}
