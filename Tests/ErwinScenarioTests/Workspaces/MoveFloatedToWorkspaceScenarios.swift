import CoreGraphics
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// A floated window sent to another workspace goes there still floating, and comes back where it
/// floated. Workspace 1 holds window 1, tiled, and window 2, floated; workspace 2 holds window 3.
@Suite("Workspaces: move-to-workspace with a floated window")
@MainActor
struct MoveFloatedToWorkspaceScenarios {
  private func scenario() async -> Scenario {
    let scenario = await Scenario(workspaces: [1: [1, 2], 2: [3]])
    await scenario.focus(2)
    await scenario.command("window float on")
    return scenario
  }

  private func isFloated(_ id: UInt32, in scenario: Scenario) -> Bool {
    scenario.windowList.first { $0.id == WindowID(id) }?.isFloated == true
  }

  @Test func withoutFollowItParksStillFloatingAndFocusStays() async {
    let scenario = await scenario()
    scenario.windowSystem.clearRecordedCalls()
    #expect(
      await scenario.command("window move-to-workspace next") == .message("moved to workspace 2"))
    #expect(scenario.isParked(2))
    #expect(scenario.workspaces == [1: 1, 2: 2, 3: 2])
    #expect(isFloated(2, in: scenario))
    #expect(scenario.list(2) == [3], "it takes no slot there")
    #expect(scenario.frame(of: 1) == scenario.rect(.full))
    #expect(scenario.shown == [1])
    #expect(scenario.windowSystem.focusCalls == [WindowID(1)])
  }

  @Test func itComesBackWhereItFloatedWhenItsNewWorkspaceIsShown() async {
    let scenario = await scenario()
    let moved = CGRect(x: 300, y: 200, width: 400, height: 300)
    await scenario.moveByHand(2, to: moved)
    await scenario.command("window move-to-workspace next")
    scenario.windowSystem.clearRecordedCalls()
    await scenario.command("workspace focus next")
    #expect(scenario.frame(of: 2) == moved)
    #expect(scenario.frame(of: 3) == scenario.rect(.full), "window 3 keeps its slot")
    #expect(scenario.windowSystem.focusCalls == [WindowID(2)], "it was the last focused there")
  }

  @Test func withFollowTheViewGoesAlongAndItIsFocused() async {
    let scenario = await scenario()
    let floated = scenario.frame(of: 2)
    scenario.windowSystem.clearRecordedCalls()
    #expect(
      await scenario.command("window move-to-workspace 3 --follow")
        == .message("moved to workspace 3"))
    #expect(scenario.shown == [3])
    #expect(scenario.frame(of: 2) == floated)
    #expect(scenario.isParked(1))
    #expect(isFloated(2, in: scenario))
    #expect(scenario.windowSystem.focusCalls == [WindowID(2)])
  }
}
