import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// Swiping between workspaces that lie one above the other (`workspaces.axis = "vertical"`):
/// window 1 is on workspace 1, window 2 on workspace 2 and window 3 on workspace 4, the one
/// before workspace 1. With the default `swipe-distance` of 0.3, a swipe up or down of 0.2
/// trackpad heights is past halfway.
@Suite("Workspaces: swipe up or down")
@MainActor
struct WorkspaceStepSwipeScenarios {
  private static var vertical: Config {
    var config = Config()
    config.workspaces.axis = .vertical
    return config
  }

  private func scenario(
    config: Config = vertical, layout: LayoutKind = .tall
  ) async -> Scenario {
    let scenario = await Scenario(
      workspaces: [1: [1], 2: [2], 4: [3]], layout: layout, config: config)
    scenario.windowSystem.clearRecordedCalls()
    return scenario
  }

  @Test func aSwipeUpBeyondHalfwayBringsInTheNextWorkspace() async {
    let scenario = await scenario()
    await scenario.swipe(.upward, travel: 0.2)
    #expect(scenario.shown == [2])
    #expect(scenario.isParked(1))
    #expect(scenario.frame(of: 2) == scenario.rect(.full))
    #expect(scenario.windowSystem.focusCalls.last == WindowID(2), "it gets the focus")
  }

  @Test func aSwipeDownBringsInThePreviousWorkspaceGoingRoundFromTheFirst() async {
    let scenario = await scenario()
    await scenario.swipe(.downward, travel: -0.2)
    #expect(scenario.shown == [4])
    #expect(scenario.frame(of: 3) == scenario.rect(.full))
  }

  @Test func aShortSwipeStaysAndMovesNothing() async {
    let scenario = await scenario()
    await scenario.swipe(.upward, travel: 0.1)
    #expect(scenario.shown == [1])
    #expect(scenario.windowSystem.moves.isEmpty)
  }

  @Test func aFlickGoesOnEvenWhenShort() async {
    let scenario = await scenario()
    await scenario.swipe(.upward, travel: 0.05, velocity: 1)
    #expect(scenario.shown == [2])
  }

  @Test func nothingMovesWhileTheFingersAreDown() async {
    let scenario = await scenario()
    await scenario.beginSwipe(.upward)
    scenario.pointer.swipe(.verticalMoved(travel: 0.25))
    await scenario.runUntilQuiet()
    #expect(scenario.shown == [1], "nothing is decided before the release")
    #expect(scenario.windowSystem.moves.isEmpty)
    #expect(scenario.windowSystem.nudges.isEmpty)
    await scenario.endSwipe()
    #expect(scenario.shown == [2])
  }

  @Test func aCommandInTheMiddleOfTheSwipeEndsIt() async {
    let scenario = await scenario()
    await scenario.beginSwipe(.upward)
    scenario.pointer.swipe(.verticalMoved(travel: 0.25))
    await scenario.command("workspace focus next")
    await scenario.endSwipe()
    #expect(scenario.shown == [2], "the release doesn't switch again")
  }

  @Test func aSwitchThatStartsMeanwhileEndsTheSwipe() async {
    let scenario = await scenario()
    await scenario.beginSwipe(.upward)
    scenario.pointer.swipe(.verticalMoved(travel: 0.25))
    await scenario.focus(2)
    #expect(scenario.shown == [2], "a window on another workspace took the focus")
    await scenario.endSwipe()
    #expect(scenario.shown == [2], "the release doesn't switch on from there")
  }

  /// A switch whose pictures are still being taken, and a swipe that can't begin: the switch goes
  /// on, its windows not placed early.
  private func expectSlideGoesOn(config: Config, swipe: (Scenario) async -> Void) async {
    var config = config
    config.slides.mode = .pictures
    let scenario = await scenario(config: config)
    scenario.slides.holdsCover = true
    await scenario.start("workspace focus next")
    await scenario.runUntilQuiet()
    await swipe(scenario)
    #expect(scenario.windowSystem.moves.isEmpty, "the slide wasn't ended")
    scenario.slides.releaseCover()
    await scenario.runUntilQuiet()
    #expect(scenario.isParked(1))
    #expect(scenario.frame(of: 2) == scenario.rect(.full))
  }

  @Test func aSidewaysSwipeThatMovesNothingLeavesASlideAlone() async {
    await expectSlideGoesOn(config: Self.vertical) { await $0.swipe(.left) }
  }

  @Test func aSwipeUpWithSwipingOffLeavesASlideAlone() async {
    var config = Self.vertical
    config.gestures.bindings = GestureBindings(workspaces: [], scroll: [])
    await expectSlideGoesOn(config: config) { await $0.swipe(.upward, travel: 0.2) }
  }

  @Test func theOverviewOnFourFingersLeavesTheSwipeUpWithThreeToTheWorkspaces() async throws {
    var config = Self.vertical
    config.gestures.bindings[.overview] = [try #require(GestureBinding(rawValue: "swipe-4"))]
    let scenario = await scenario(config: config)
    await scenario.swipe(.upward, travel: 0.2)
    #expect(scenario.shown == [2])
    #expect(scenario.overview.prepared.isEmpty)
    await scenario.swipe(.upward, fingers: 4)
    #expect(!scenario.overview.prepared.isEmpty)
  }

  @Test func aSidewaysSwipeMovesNothingOnALayoutThatDoesntScroll() async {
    let scenario = await scenario()
    await scenario.swipe(.left)
    #expect(scenario.shown == [1])
    #expect(scenario.windowSystem.moves.isEmpty)
    #expect(scenario.windowSystem.nudges.isEmpty)
  }

  @Test func aSidewaysSwipeStillScrollsAStrip() async {
    let scenario = await Scenario(
      workspaces: [1: [1, 2, 3], 2: [4]], layout: .strip, config: Self.vertical)
    await scenario.focus(1)
    scenario.windowSystem.clearRecordedCalls()
    await scenario.swipe(.left)
    #expect(scenario.isParked(1))
    #expect(scenario.frame(of: 2) == scenario.rect(.leftHalf))
    #expect(scenario.frame(of: 3) == scenario.rect(.rightHalf))
  }

  @Test func withSideBySideWorkspacesASwipeUpStillOpensTheOverview() async {
    var config = Config()
    config.gestures.bindings[.overview] = [.swipe3]
    let scenario = await scenario(config: config)
    await scenario.swipe(.upward)
    #expect(!scenario.overview.prepared.isEmpty)
    #expect(scenario.shown == [1])
  }
}
