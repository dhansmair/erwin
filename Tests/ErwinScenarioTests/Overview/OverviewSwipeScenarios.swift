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
    config.gestures.overview = true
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
    #expect(settle.motion.end == (isShown ? 1 : 0))
    #expect(scenario.overview.isShown == isShown)
    #expect(
      await scenario.command("overview hide")
        == (isShown ? .message("overview hidden") : .message("the overview isn't shown")))
  }

  /// Closing into the card under the pointer: workspace 2's, on display 1.
  @Test func aSwipeDownOverAnotherCardSwitchesToIt() async throws {
    let scenario = await makeScenario(config: Self.swiping)
    await scenario.swipe(.upward)
    let card = try #require(scenario.overview.prepared.last?.rows[0].cards[1])
    await scenario.movePointer(to: CGPoint(x: card.frame.midX, y: card.frame.midY))

    await scenario.swipe(.downward)

    #expect(scenario.overview.settled.last?.target == 2)
    #expect(!scenario.overview.isShown)
    #expect(scenario.shown == [2, 5])
    #expect(scenario.focused == 3)
  }

  /// The zoom into the card is the switch: no slide plays out once the overview has gone.
  @Test func aSwipeDownIntoACardSwitchesWithoutASlide() async throws {
    let scenario = await Scenario.overview(config: Self.swiping, animates: true)
    await scenario.swipe(.upward)
    let card = try #require(scenario.overview.prepared.last?.rows[0].cards[1])
    await scenario.movePointer(to: CGPoint(x: card.frame.midX, y: card.frame.midY))
    scenario.windowSystem.clearRecordedCalls()

    await scenario.swipe(.downward)

    #expect(scenario.windowSystem.nudges.isEmpty)
    #expect(scenario.shown == [2, 5])
  }

  @Test func aSwipeDownBesideTheCardsClosesIntoTheCurrentWorkspace() async {
    let scenario = await makeScenario(config: Self.swiping)
    await scenario.swipe(.upward)
    await scenario.movePointer(to: CGPoint(x: 5, y: 30))

    await scenario.swipe(.downward)

    #expect(scenario.overview.settled.last?.target == nil)
    #expect(scenario.shown == [1, 5])
    #expect(scenario.focused == 1)
  }

  @Test func aShortSwipeDownLeavesItShown() async throws {
    let scenario = await makeScenario(config: Self.swiping)
    await scenario.swipe(.upward)
    let card = try #require(scenario.overview.prepared.last?.rows[0].cards[1])
    await scenario.movePointer(to: CGPoint(x: card.frame.midX, y: card.frame.midY))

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

    #expect(scenario.overview.settled.map(\.motion.end) == [0])
    #expect(!scenario.overview.isShown)
    #expect(scenario.shown == [2, 5])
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
    config.gestures.overview = false
    config.gestures.swipe = false
    let scenario = await makeScenario(config: config)
    #expect(scenario.pointer.swipeFingers == nil, "no swipe is watched")

    await scenario.swipe(.upward)

    #expect(scenario.overview.prepared.isEmpty)
  }

  /// The swipes are watched for the overview alone; sideways ones switch nothing.
  /// A swipe meant for Mission Control mustn't bring up macOS's prompt.
  @Test func withoutScreenRecordingASwipeAsksNothing() async {
    let scenario = await makeScenario(config: Self.swiping)
    scenario.overview.canTakePictures = false

    await scenario.swipe(.upward)

    #expect(scenario.overview.permissionPrompts == 0)
    #expect(scenario.overview.prepared.isEmpty)
    #expect(!scenario.overview.isShown)
  }

  @Test func withTilingOffASwipeUpDoesNothing() async {
    let scenario = await makeScenario(config: Self.swiping)
    await scenario.command("tiling off")

    await scenario.swipe(.upward)

    #expect(scenario.overview.prepared.isEmpty)
    #expect(scenario.overview.settled.isEmpty)
  }

  @Test func withSidewaysSwipesOffASwipeUpStillShowsIt() async {
    var config = Self.swiping
    config.gestures.swipe = false
    let scenario = await makeScenario(config: config)
    #expect(scenario.pointer.swipeFingers == 3, "watched for the overview")

    await scenario.swipe(.left)
    #expect(scenario.shown == [1, 5])
    await scenario.swipe(.upward)

    #expect(scenario.overview.isShown)
  }
}
