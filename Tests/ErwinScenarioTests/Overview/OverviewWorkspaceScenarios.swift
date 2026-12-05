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
}
