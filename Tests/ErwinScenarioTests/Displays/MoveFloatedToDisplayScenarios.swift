import CoreGraphics
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// A floated window sent to a workspace on another display goes there still floating, to the same
/// place on that display. The laptop (`main`, display 1, workspaces 1 to 4) holds window 1, tiled,
/// and window 2, floated; the external display above it (`secondary`, display 2, workspaces 5 to
/// 8) holds window 3 on workspace 5.
@Suite("Several displays: sending a floated window to another display")
@MainActor
struct MoveFloatedToDisplayScenarios {
  private func scenario() async -> Scenario {
    let scenario = await Scenario(
      displays: [FakeDisplays.main, FakeDisplays.secondary], workspaces: [1: [1, 2], 5: [3]])
    await scenario.focus(2)
    await scenario.command("window float on")
    return scenario
  }

  private func carried(_ frame: CGRect?) -> CGRect? {
    frame.map {
      DisplayGeometry.frame($0, carriedFrom: FakeDisplays.main, to: FakeDisplays.secondary)
    }
  }

  private func isFloated(_ id: UInt32, in scenario: Scenario) -> Bool {
    scenario.windowList.first { $0.id == WindowID(id) }?.isFloated == true
  }

  @Test func moveToDisplayTakesItToTheSamePlaceThereStillFloating() async {
    let scenario = await scenario()
    let floated = scenario.frame(of: 2)
    #expect(
      await scenario.command("window move-to-display 2") == .message("moved to display 2"))
    #expect(scenario.workspaces[2] == 5)
    #expect(scenario.frame(of: 2) == carried(floated))
    #expect(isFloated(2, in: scenario))
    #expect(scenario.list(5) == [3], "it takes no slot there")
    #expect(scenario.frame(of: 3) == scenario.rect(.full, display: 2))
    #expect(scenario.focusedDisplay == 1)
    #expect(scenario.windowSystem.focusCalls.last == WindowID(1))
  }

  @Test func withFollowTheFocusGoesAlong() async {
    let scenario = await scenario()
    await scenario.command("window move-to-display 2 --follow")
    #expect(scenario.focusedDisplay == 2)
    #expect(scenario.windowSystem.focusCalls.last == WindowID(2))
  }

  @Test func toAParkedWorkspaceThereItParksAndComesBackToTheSamePlace() async {
    let scenario = await scenario()
    let floated = scenario.frame(of: 2)
    #expect(
      await scenario.command("window move-to-workspace 6") == .message("moved to workspace 6"))
    #expect(scenario.workspaces[2] == 6)
    #expect(scenario.isParked(2))
    #expect(
      scenario.frame(of: 2)?.minY == carried(floated)?.minY, "it waits at its height there")
    await scenario.command("workspace focus 6")
    #expect(scenario.frame(of: 2) == carried(floated))
    #expect(isFloated(2, in: scenario))
  }

  @Test func withFollowToAParkedWorkspaceThereItIsShownAtTheSamePlace() async {
    let scenario = await scenario()
    let floated = scenario.frame(of: 2)
    await scenario.command("window move-to-workspace 6 --follow")
    #expect(scenario.shown == [1, 6])
    #expect(scenario.workspaces[2] == 6)
    #expect(scenario.frame(of: 2) == carried(floated))
    #expect(scenario.isParked(3))
    #expect(scenario.focusedDisplay == 2)
    #expect(scenario.windowSystem.focusCalls.last == WindowID(2))
  }
}
