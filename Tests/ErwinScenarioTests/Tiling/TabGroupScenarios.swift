import ErwinCore
import ErwinProtocol
import Testing

@testable import ErwinServer

/// A native tab group is one window to erwin, the tab shown: another tab shown in its place
/// takes its slot, and a window merged into a group leaves its own.
@Suite("Tiling: tab groups")
@MainActor
struct TabGroupScenarios {
  @Test func aTabShownInAWindowsPlaceKeepsItsSlotAndMovesNothing() async {
    let scenario = await Scenario(workspaces: [1: [1, 2, 3]])
    // A window that just opened would go after the focused one instead.
    await scenario.focus(3)
    let slot = scenario.frame(of: 2)
    scenario.harness.windowSystem.clearRecordedCalls()
    await scenario.showTab(9, inPlaceOf: 2)
    #expect(scenario.list(1) == [1, 9, 3])
    #expect(scenario.frame(of: 9) == slot)
    #expect(scenario.harness.windowSystem.moves.isEmpty)
  }

  /// Terminal's first tab opens taller than its window, its top moved up (#146).
  @Test func aTabShownTallerThanTheWindowIsPutBackInItsSlot() async {
    let scenario = await Scenario(workspaces: [1: [1, 2, 3]])
    await scenario.focus(3)
    let slot = scenario.frame(of: 2)
    scenario.harness.windowSystem.clearRecordedCalls()
    await scenario.showTab(9, inPlaceOf: 2, grownBy: 45)
    #expect(scenario.list(1) == [1, 9, 3])
    #expect(scenario.frame(of: 9) == slot)
    #expect(Set(scenario.harness.windowSystem.moves.map(\.id)) == [WindowID(9)], "only the tab")
  }

  @Test func withTilingOffATabShownTallerStaysWhereItOpened() async {
    let scenario = await Scenario(workspaces: [1: [1, 2, 3]])
    await scenario.focus(3)
    await scenario.command("tiling off")
    scenario.harness.windowSystem.clearRecordedCalls()
    await scenario.showTab(9, inPlaceOf: 2, grownBy: 45)
    #expect(scenario.harness.windowSystem.moves.isEmpty)
  }

  @Test func commandsActOnTheTabShownAfterIt() async {
    let scenario = await Scenario(workspaces: [1: [1, 2]])
    await scenario.focus(2)
    await scenario.showTab(9, inPlaceOf: 2)
    #expect(scenario.harness.manager.registry.focusedID == WindowID(9))
    #expect(
      await scenario.command("window move-to-workspace 2") == .message("moved to workspace 2"))
    #expect(scenario.list(2) == [9])
    #expect(scenario.list(1) == [1])
  }

  @Test func aFloatedGroupStaysFloated() async {
    let scenario = await Scenario(workspaces: [1: [1, 2]])
    await scenario.focus(2)
    #expect(await scenario.command("window float on") == .ok)
    await scenario.showTab(9, inPlaceOf: 2)
    #expect(scenario.harness.manager.model.isFloated(WindowID(9)))
    #expect(scenario.list(1) == [1])
  }

  @Test func aTabShownOnAParkedWorkspaceStaysThereParked() async {
    let scenario = await Scenario(workspaces: [1: [1], 2: [2, 3]])
    await scenario.showTab(9, inPlaceOf: 2)
    #expect(scenario.list(2) == [9, 3])
    #expect(scenario.isParked(9))
  }

  @Test func aWindowMergedIntoAGroupLeavesItsSlotWithoutHandingOnTheFocus() async {
    let scenario = await Scenario(workspaces: [1: [1, 2, 3]])
    await scenario.focus(3)
    scenario.harness.windowSystem.clearRecordedCalls()
    await scenario.mergeIntoTabGroup(3)
    #expect(scenario.list(1) == [1, 2])
    #expect(scenario.frame(of: 1) == scenario.rect(.leftHalf))
    #expect(scenario.frame(of: 2) == scenario.rect(.rightHalf))
    #expect(scenario.harness.windowSystem.focusCalls.isEmpty, "it didn't close")
  }
}
