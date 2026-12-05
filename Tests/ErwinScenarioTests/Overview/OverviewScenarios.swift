import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinProtocol
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// The overview of every display's workspaces. Display 1 shows workspace 1 (windows 1 and 2);
/// workspace 2 holds window 3, parked; display 2, above, shows workspace 5 (window 4).
@Suite("Overview")
@MainActor
struct OverviewScenarios {
  private func makeScenario(config: Config = Config()) async -> Scenario {
    let scenario = await Scenario(
      displays: [FakeDisplays.main, FakeDisplays.secondary],
      workspaces: [1: [1, 2], 2: [3], 5: [4]], showing: [1, 5], config: config)
    await scenario.focus(1)
    return scenario
  }

  @Test func showingItHandsOverEveryDisplaysWorkspaces() async throws {
    let scenario = await makeScenario()

    #expect(await scenario.command("overview show") == .message("overview shown"))

    let scene = try #require(scenario.overview.shown.last)
    #expect(scene.rows.map { $0.cards.map(\.number) } == [[1, 2, 3, 4], [5, 6, 7, 8]])
    #expect(scene.rows.map { $0.cards.filter(\.isCurrent).map(\.number) } == [[1], [5]])
    let parked = try #require(scene.rows[0].cards[1].windows.first)
    #expect(parked.id == WindowID(3))
    #expect(scenario.isParked(3), "the window stays parked")
    #expect(FakeDisplays.main.visibleFrame.contains(parked.frame), "shown in its slot")
  }

  @Test func toggleShowsItThenHidesIt() async {
    let scenario = await makeScenario()

    await scenario.command("overview toggle")
    #expect(scenario.overview.isShown)
    await scenario.command("overview toggle")

    #expect(!scenario.overview.isShown)
    #expect(scenario.overview.hidden == [nil])
    #expect(scenario.focused == 1, "the keys go back to the window that had them")
  }

  @Test func showingItTwiceOrHidingItWhenItIsntShownChangesNothing() async {
    let scenario = await makeScenario()

    #expect(await scenario.command("overview hide") == .message("the overview isn't shown"))
    await scenario.command("overview show")
    #expect(await scenario.command("overview show") == .message("the overview is already shown"))
    #expect(scenario.overview.shown.count == 1)
    #expect(scenario.overview.hidden.isEmpty)
  }

  @Test func pickingAWorkspaceSwitchesToItAndClosesIntoItsCard() async {
    let scenario = await makeScenario()
    await scenario.command("overview show")

    scenario.overview.send(.picked(2))
    await scenario.runUntilQuiet()

    #expect(scenario.overview.hidden == [2])
    #expect(scenario.shown == [2, 5])
    #expect(scenario.focused == 3)
    #expect(scenario.isParked(1) && scenario.isParked(2))
  }

  @Test func pickingAWorkspaceOnTheOtherDisplayFocusesIt() async {
    let scenario = await makeScenario()
    await scenario.command("overview show")

    scenario.overview.send(.picked(5))
    await scenario.runUntilQuiet()

    #expect(scenario.overview.hidden == [5])
    #expect(scenario.focusedDisplay == 2)
    #expect(scenario.focused == 4)
  }

  /// A pick is a command: it cancels the wait for a focus on a parked window (here Cmd-Tab to
  /// window 3 just before), which would otherwise bring that window's workspace in after it.
  @Test func aPickCancelsAPendingFocusOnAParkedWindow() async {
    let scenario = await makeScenario()
    await scenario.command("overview show")
    scenario.harness.windowSystem.send(.focused(WindowID(3)))
    await scenario.harness.settle()

    scenario.overview.send(.picked(5))
    await scenario.runUntilQuiet()

    #expect(scenario.shown == [1, 5])
    #expect(scenario.focused == 4)
  }

  @Test func pickingTheCurrentWorkspaceGivesItTheKeysBack() async {
    let scenario = await makeScenario()
    await scenario.command("overview show")
    scenario.windowSystem.clearRecordedCalls()

    scenario.overview.send(.picked(1))
    await scenario.runUntilQuiet()

    #expect(scenario.overview.hidden == [1])
    #expect(scenario.shown == [1, 5])
    #expect(scenario.focused == 1)
  }

  @Test func dismissingItLeavesTheWorkspacesAsTheyWere() async {
    let scenario = await makeScenario()
    await scenario.command("overview show")

    scenario.overview.send(.dismissed)
    await scenario.runUntilQuiet()

    #expect(scenario.overview.hidden == [nil])
    #expect(scenario.shown == [1, 5])
    #expect(scenario.focused == 1)
  }

  @Test func whatIsPickedAfterItClosedIsIgnored() async {
    let scenario = await makeScenario()
    await scenario.command("overview toggle")
    await scenario.command("overview toggle")

    scenario.overview.send(.picked(2))
    await scenario.runUntilQuiet()

    #expect(scenario.shown == [1, 5])
    #expect(scenario.overview.hidden == [nil])
  }

  @Test func anotherCommandClosesIt() async {
    let scenario = await makeScenario()
    await scenario.command("overview show")

    await scenario.command("workspace focus 2")

    #expect(scenario.overview.hidden == [nil])
    #expect(scenario.shown == [2, 5])
  }

  /// erwind took the keys for the overview; a command that focuses nothing itself mustn't leave
  /// them with erwind.
  @Test func aCommandThatClosesItGivesTheKeysBack() async {
    let scenario = await makeScenario()
    await scenario.command("overview show")
    scenario.windowSystem.clearRecordedCalls()

    await scenario.command("layout next")

    #expect(scenario.overview.hidden == [nil])
    #expect(scenario.focused == 1)
  }

  @Test func withoutScreenRecordingItAsksAndShowsNothing() async {
    let scenario = await makeScenario()
    scenario.overview.canTakePictures = false

    let response = await scenario.command("overview show")

    #expect(response == .error(OverviewFailure.noScreenRecording.description))
    #expect(scenario.overview.permissionPrompts == 1)
    #expect(await scenario.command("overview hide") == .message("the overview isn't shown"))
  }

  @Test func withTilingOffItIsRefused() async {
    let scenario = await makeScenario()
    await scenario.command("tiling off")

    #expect(await scenario.command("overview show") == .error(Refusal.tilingOffText))
    #expect(scenario.overview.shown.isEmpty)
  }

  @Test func focusDoesntFollowTheMouseUnderIt() async {
    var following = Config()
    following.mouse.focusFollows = true
    following.mouse.gapResize = false
    let scenario = await makeScenario(config: following)
    await scenario.command("overview show")
    scenario.windowSystem.clearRecordedCalls()

    await scenario.movePointer(to: CGPoint(x: 1300, y: 600))

    #expect(scenario.windowSystem.focusCalls.isEmpty)
  }

  @Test func aSwipeUnderItSwitchesNothing() async {
    let scenario = await makeScenario()
    await scenario.command("overview show")

    await scenario.swipe(.left)

    #expect(scenario.shown == [1, 5])
    #expect(scenario.overview.isShown)
  }

  /// The overview's swipe turned on (`gestures.overview`), as it is off by default.
  private static var swiping: Config {
    var config = Config()
    config.gestures.overview = true
    return config
  }

  @Test func theSwipeIsOffByDefault() async {
    let scenario = await makeScenario()

    await scenario.swipe(.upward)

    #expect(scenario.overview.shown.isEmpty)
  }

  @Test func aSwipeUpShowsItAndASwipeDownHidesIt() async {
    let scenario = await makeScenario(config: Self.swiping)

    await scenario.swipe(.upward)
    #expect(scenario.overview.isShown)
    await scenario.swipe(.upward)
    #expect(scenario.overview.shown.count == 1, "already shown")
    await scenario.swipe(.downward)

    #expect(!scenario.overview.isShown)
    #expect(scenario.focused == 1)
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

    #expect(scenario.overview.shown.isEmpty)
  }

  /// The swipes are watched for the overview alone; sideways ones switch nothing.
  /// A swipe meant for Mission Control mustn't bring up macOS's prompt.
  @Test func withoutScreenRecordingASwipeAsksNothing() async {
    let scenario = await makeScenario(config: Self.swiping)
    scenario.overview.canTakePictures = false

    await scenario.swipe(.upward)

    #expect(scenario.overview.permissionPrompts == 0)
    #expect(scenario.overview.shown.isEmpty)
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

  @Test func stoppingErwindClosesIt() async {
    let scenario = await makeScenario()
    await scenario.command("overview show")

    await scenario.stop()

    #expect(scenario.overview.hidden == [nil])
  }
}
