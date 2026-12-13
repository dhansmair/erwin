import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinProtocol
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// Switching workspaces while the overview is shown (`Scenario.overview`): it stays open, shows
/// the workspace that came into view as the current one, and closes into it.
@Suite("Overview: the current workspace")
@MainActor
struct OverviewWorkspaceScenarios {
  @Test func switchingWorkspacesKeepsItOpenAndShowsTheNewOne() async throws {
    let scenario = await Scenario.overview()
    await scenario.command("overview show")

    #expect(await scenario.command("workspace focus 2") == .message("workspace 2"))

    #expect(scenario.overview.isShown)
    #expect(scenario.overview.hidden.isEmpty)
    #expect(scenario.shown == [2, 5])
    let scene = try #require(scenario.overview.refreshed.last)
    #expect(scene.rows.map { $0.cards.filter(\.isCurrent).map(\.number) } == [[2], [5]])
  }

  /// The overview has the keys, for Esc and the numbers, until it closes.
  @Test func theKeysStayWithItUntilItCloses() async {
    let scenario = await Scenario.overview()
    await scenario.command("overview show")
    scenario.windowSystem.clearRecordedCalls()

    await scenario.command("workspace focus next")
    #expect(scenario.windowSystem.focusCalls.isEmpty, "not yet")
    scenario.overview.send(.dismissed)
    await scenario.runUntilQuiet()

    #expect(scenario.shown == [2, 5])
    #expect(scenario.focused == 3)
  }

  /// The overview hides the switch, so the windows don't slide behind it.
  @Test func theWindowsDontSlideBehindIt() async {
    let scenario = await Scenario.overview(animates: true)
    await scenario.command("overview show")
    scenario.windowSystem.clearRecordedCalls()

    await scenario.command("workspace focus 2")

    #expect(scenario.windowSystem.nudges.isEmpty)
    #expect(scenario.isParked(1) && !scenario.isParked(3))
  }

  @Test func aWorkspaceOnTheOtherDisplayBecomesItsCurrentOne() async throws {
    let scenario = await Scenario.overview()
    await scenario.command("overview show")

    await scenario.command("workspace focus 6")

    let scene = try #require(scenario.overview.refreshed.last)
    #expect(scene.rows.map { $0.cards.filter(\.isCurrent).map(\.number) } == [[1], [6]])
    #expect(scenario.focusedDisplay == 2)
  }

  @Test func nextWithinAllGoesOnToTheOtherDisplaysRow() async throws {
    let scenario = await Scenario.overview()
    await scenario.command("overview show")
    await scenario.command("workspace focus 4")

    #expect(
      await scenario.command("workspace focus next --within all") == .message("workspace 5"))

    let scene = try #require(scenario.overview.refreshed.last)
    #expect(scene.rows.map { $0.cards.filter(\.isCurrent).map(\.number) } == [[4], [5]])
    #expect(scenario.focusedDisplay == 2)
    scenario.overview.send(.dismissed)
    await scenario.runUntilQuiet()
    #expect(scenario.shown == [4, 5])
  }

  /// One card is 0.3 trackpad widths (`gestures.swipe-distance`); fingers moving left go to the
  /// next workspace, as outside the overview.
  @Test func aSidewaysSwipeMovesTheHighlightWithTheFingers() async throws {
    let scenario = await Scenario.overview()
    await scenario.command("overview show")

    scenario.pointer.swipe(.began)
    scenario.pointer.swipe(.moved(offset: -0.15))
    await scenario.runUntilQuiet()

    #expect(abs(try #require(scenario.overview.highlighted.last) - 0.5) < 1e-9)
    #expect(scenario.shown == [1, 5], "nothing switches before the fingers lift")
  }

  @Test func aSidewaysSwipeSwitchesToWhereTheHighlightSettles() async throws {
    let scenario = await Scenario.overview()
    await scenario.command("overview show")

    await scenario.swipe(.left)

    #expect(scenario.overview.isShown)
    #expect(scenario.shown == [2, 5])
    let scene = try #require(scenario.overview.refreshed.last)
    #expect(scene.rows.map { $0.cards.filter(\.isCurrent).map(\.number) } == [[2], [5]])
  }

  @Test func aShortSidewaysSwipeGoesBack() async {
    let scenario = await Scenario.overview()
    await scenario.command("overview show")

    scenario.pointer.swipe(.began)
    scenario.pointer.swipe(.moved(offset: -0.05))
    scenario.pointer.swipe(.ended(velocity: 0))
    await scenario.runUntilQuiet()

    #expect(scenario.shown == [1, 5])
    #expect(scenario.overview.refreshed.count == 1, "the highlight goes back")
  }

  /// Unlike outside the overview, the swipe goes round: before the first workspace comes the
  /// last.
  @Test func aSidewaysSwipeBeforeTheFirstWorkspaceGoesRoundToTheLast() async {
    let scenario = await Scenario.overview()
    await scenario.command("overview show")
    let row = scenario.harness.manager.rows.focused
    #expect(row.currentIndex == 0)

    await scenario.swipe(.right)

    #expect(scenario.overview.isShown)
    #expect(scenario.shown == [row.number(at: row.count - 1), 5])
  }

  /// Like outside the overview, the swipe moves the row of the display under the pointer.
  @Test func aSidewaysSwipeOnTheOtherDisplayMovesItsRow() async {
    let scenario = await Scenario.overview()
    await scenario.command("overview show")
    let other = FakeDisplays.secondary.frame
    await scenario.movePointer(to: CGPoint(x: other.midX, y: other.midY))

    await scenario.swipe(.left)

    #expect(scenario.shown == [1, 6])
    #expect(scenario.overview.isShown)
  }

  /// A swipe over a display with one workspace does nothing, so the keys still go back to the
  /// display they were on when the overview closes.
  @Test func aSidewaysSwipeOverARowOfOneLeavesTheFocusedDisplay() async {
    var config = Config()
    config.gestures.bindings[.overview] = [.swipe3]
    config.displays = [1: [1, 2, 3, 4], 2: [5]]
    let scenario = await Scenario.overview(config: config)
    await scenario.command("overview show")
    let other = FakeDisplays.secondary.frame
    await scenario.movePointer(to: CGPoint(x: other.midX, y: other.midY))

    await scenario.swipe(.left)

    #expect(scenario.focusedDisplay == 1)
  }

  @Test func withSidewaysSwipesOffItMovesNothing() async {
    var config = Config()
    config.gestures.bindings = GestureBindings(workspaces: [], scroll: [])
    config.gestures.bindings[.overview] = [.swipe3]
    let scenario = await Scenario.overview(config: config)
    await scenario.command("overview show")

    await scenario.swipe(.left)

    #expect(scenario.shown == [1, 5])
    #expect(scenario.overview.highlighted.isEmpty)
  }

  /// erwind lost the Accessibility permission during the swipe, so nothing can switch: the
  /// highlight goes back rather than stay where the fingers left it.
  @Test func aSwipeThatCantSwitchTakesTheHighlightBack() async {
    let scenario = await Scenario.overview()
    await scenario.command("overview show")
    scenario.pointer.swipe(.began)
    scenario.pointer.swipe(.moved(offset: -0.25))
    await scenario.runUntilQuiet()

    scenario.harness.manager.state = .waitingForPermission
    scenario.pointer.swipe(.ended(velocity: 0))
    await scenario.runUntilQuiet()

    #expect(scenario.shown == [1, 5])
    #expect(scenario.overview.refreshed.count == 1, "the highlight goes back")
  }

  /// A display plugged in again during the swipe takes its workspaces home, so the row the swipe
  /// began on is shorter when the fingers lift than where they left the highlight.
  @Test func aRowThatShrankDuringTheSwipeEndsOnItsLastWorkspace() async throws {
    let scenario = await Scenario.overview()
    await scenario.changeDisplays(to: [FakeDisplays.main])
    await scenario.command("overview show")
    let row = scenario.harness.manager.rows.focused
    let count = row.count
    scenario.pointer.swipe(.began)
    scenario.pointer.swipe(.moved(offset: -0.3 * Double(count - 1 - row.currentIndex)))
    await scenario.runUntilQuiet()

    await scenario.changeDisplays(to: [FakeDisplays.main, FakeDisplays.secondary])
    #expect(scenario.harness.manager.rows.focused.count < count)
    scenario.pointer.swipe(.ended(velocity: 0))
    await scenario.runUntilQuiet()

    #expect(scenario.shown == [4, 5])
  }

  @Test func aCommandDuringTheSwipeTakesTheHighlightBack() async {
    let scenario = await Scenario.overview()
    await scenario.command("overview show")
    scenario.pointer.swipe(.began)
    scenario.pointer.swipe(.moved(offset: -0.25))
    await scenario.runUntilQuiet()

    await scenario.command("workspace focus 4")
    scenario.pointer.swipe(.ended(velocity: 0))
    await scenario.runUntilQuiet()

    #expect(scenario.shown == [4, 5])
    #expect(scenario.overview.isShown)
  }
}
