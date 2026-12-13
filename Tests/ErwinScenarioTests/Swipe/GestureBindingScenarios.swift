import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

/// Which swipe does what is set per action (`[gestures]`), whichever way the workspaces lie.
@Suite("Gesture bindings")
@MainActor
struct GestureBindingScenarios {
  private static func binding(_ name: String) throws -> GestureBinding {
    try #require(GestureBinding(rawValue: name))
  }

  /// A swipe of `gesture` that travels `travel` (negative towards the next) and lifts at rest.
  private func swipe(_ gesture: SwipeGesture, travel: Double, in scenario: Scenario) async {
    for update: SwipeUpdate in [
      .began(gesture, towards: travel < 0 ? .next : .prev), .moved(travel: travel / 2),
      .moved(travel: travel), .ended(velocity: 0),
    ] {
      scenario.pointer.swipe(update)
    }
    await scenario.harness.settle()
  }

  @Test func aScrollBoundUpAndDownScrollsAStripWhileTheSidewaysSwipeSwitches() async throws {
    var config = Config()
    config.gestures.bindings[.scroll] = [try Self.binding("swipe-3-vertical")]
    let scenario = await Scenario(
      workspaces: [1: [1, 2, 3], 2: [4]], layout: .strip, config: config)
    await scenario.focus(1)

    await scenario.swipe(.upward, travel: 0.18)
    #expect(scenario.isParked(1), "up scrolls towards the windows on the right")
    #expect(scenario.frame(of: 2) == scenario.rect(.leftHalf))
    #expect(scenario.shown == [1])

    await scenario.swipe(.left)
    #expect(scenario.shown == [2], "sideways switches, even on a strip")
  }

  @Test func theOverviewOnAHorizontalSwipeOpensGoingLeftAndClosesGoingRight() async throws {
    var config = Config()
    config.gestures.bindings[.overview] = [try Self.binding("swipe-4-horizontal")]
    let scenario = await Scenario.overview(config: config)
    let gesture = SwipeGesture(fingers: 4, direction: .horizontal)
    let distance = config.gestures.overviewDistance

    await swipe(gesture, travel: -distance, in: scenario)
    #expect(scenario.overview.isShown)

    await swipe(gesture, travel: distance, in: scenario)
    #expect(!scenario.overview.isShown)
  }

  @Test(arguments: [
    SwipeGesture(fingers: 4, direction: .vertical),
    SwipeGesture(fingers: 3, direction: .horizontal),
  ])
  func eachSwipeInTheOverviewsListOpensIt(gesture: SwipeGesture) async throws {
    var config = Config()
    config.workspaces.axis = .vertical
    config.gestures.bindings[.scroll] = []
    config.gestures.bindings[.overview] = [
      try Self.binding("swipe-4"), try Self.binding("swipe-3-horizontal"),
    ]
    let scenario = await Scenario.overview(config: config)

    await swipe(gesture, travel: -config.gestures.overviewDistance, in: scenario)
    #expect(scenario.overview.isShown)
  }

  @Test func aSwipeBoundToNothingDoesNothing() async {
    var config = Config()
    config.gestures.bindings[.workspaces] = []
    let scenario = await Scenario(workspaces: [1: [1], 2: [2]], config: config)
    scenario.windowSystem.clearRecordedCalls()

    await scenario.swipe(.left)
    #expect(scenario.shown == [1])
    #expect(scenario.windowSystem.moves.isEmpty)
  }
}
