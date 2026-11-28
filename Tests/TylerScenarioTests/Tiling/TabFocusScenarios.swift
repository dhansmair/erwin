import Testing
import TylerCore
import TylerProtocol
import TylerTestSupport

@testable import TylerServer

/// `window focus next-tab` and `prev-tab`: window 2 is a tab group of three, between windows 1
/// and 3.
@Suite("Tiling: focusing a tab")
@MainActor
struct TabFocusScenarios {
  private func scenario(showing tab: Int) async -> Scenario {
    let scenario = await Scenario(workspaces: [1: [1, 2, 3]])
    await scenario.focus(2)
    scenario.harness.windowSystem.tabs[WindowID(2)] = TabPosition(index: tab, count: 3)
    scenario.harness.windowSystem.clearRecordedCalls()
    return scenario
  }

  @Test func theNextTabIsShownAndTakesTheSlotAndTheFocus() async {
    let scenario = await scenario(showing: 0)
    let slot = scenario.frame(of: 2)
    #expect(await scenario.command("window focus next-tab") == .ok)
    let windowSystem = scenario.harness.windowSystem
    #expect(windowSystem.selectTabCalls == [FakeWindowSystem.TabSelection(WindowID(2), 1)])
    #expect(windowSystem.focusCalls.isEmpty, "the group is in front already")
    await scenario.showTab(9, inPlaceOf: 2)
    #expect(scenario.list(1) == [1, 9, 3])
    #expect(scenario.frame(of: 9) == slot)
    #expect(scenario.harness.manager.registry.focusedID == WindowID(9))
  }

  /// Its app may not answer, which would hold up a switch within the group.
  @Test func aTabWithinTheGroupAsksNoOtherApp() async {
    let scenario = await scenario(showing: 0)
    #expect(await scenario.command("window focus next-tab") == .ok)
    #expect(scenario.harness.windowSystem.tabReads == [WindowID(2)])
  }

  @Test func aLoneGroupPastItsLastTabShowsItsFirstWithoutFocusingAgain() async {
    let scenario = await Scenario(workspaces: [1: [2]])
    await scenario.focus(2)
    let windowSystem = scenario.harness.windowSystem
    windowSystem.tabs[WindowID(2)] = TabPosition(index: 2, count: 3)
    windowSystem.clearRecordedCalls()
    #expect(await scenario.command("window focus next-tab") == .ok)
    #expect(windowSystem.selectTabCalls == [FakeWindowSystem.TabSelection(WindowID(2), 0)])
    #expect(windowSystem.focusCalls.isEmpty)
  }

  @Test func thePreviousTabIsShown() async {
    let scenario = await scenario(showing: 2)
    #expect(await scenario.command("window focus prev-tab") == .ok)
    #expect(
      scenario.harness.windowSystem.selectTabCalls == [
        FakeWindowSystem.TabSelection(WindowID(2), 1)
      ])
  }

  @Test(arguments: [("next-tab", 2, UInt32(3)), ("prev-tab", 0, 1)])
  func pastTheGroupsEndTheNeighbourIsFocused(target: String, shown: Int, expected: UInt32) async {
    let scenario = await scenario(showing: shown)
    #expect(await scenario.command("window focus \(target)") == .ok)
    #expect(scenario.harness.windowSystem.selectTabCalls.isEmpty)
    #expect(scenario.harness.windowSystem.focusCalls == [WindowID(expected)])
  }

  /// So that `prev-tab` goes back to where `next-tab` came from.
  @Test(arguments: [("next-tab", 2, UInt32(3), 0), ("prev-tab", 0, 1, 3)])
  func aGroupMovedIntoIsFocusedThenShowsItsFirstOrLastTab(
    target: String, shown: Int, neighbour: UInt32, tab: Int
  ) async {
    let scenario = await scenario(showing: shown)
    let windowSystem = scenario.harness.windowSystem
    windowSystem.tabs[WindowID(neighbour)] = TabPosition(index: 2, count: 4)
    #expect(await scenario.command("window focus \(target)") == .ok)
    #expect(windowSystem.focusCalls == [WindowID(neighbour)])
    #expect(
      windowSystem.selectTabCalls == [FakeWindowSystem.TabSelection(WindowID(neighbour), tab)])
  }

  @Test func aWindowWithoutTabsIsOneTab() async {
    let scenario = await Scenario(workspaces: [1: [1, 2]])
    await scenario.focus(1)
    scenario.harness.windowSystem.clearRecordedCalls()
    #expect(await scenario.command("window focus next-tab") == .ok)
    #expect(scenario.harness.windowSystem.focusCalls == [WindowID(2)])
  }

  /// Another app took the focus without a window of its own (the desktop, say): keys would go
  /// to that app, so the group's app comes to the front first.
  @Test func aGroupWhoseAppIsntInFrontIsFocusedFirst() async {
    let scenario = await scenario(showing: 0)
    scenario.harness.windowSystem.send(.focused(nil))
    await scenario.runUntilQuiet()
    scenario.harness.windowSystem.clearRecordedCalls()
    #expect(await scenario.command("window focus next-tab") == .ok)
    #expect(scenario.harness.windowSystem.focusCalls == [WindowID(2)])
    #expect(
      scenario.harness.windowSystem.selectTabCalls == [
        FakeWindowSystem.TabSelection(WindowID(2), 1)
      ])
  }

  @Test func aGroupThatCantBeFocusedKeepsItsTab() async {
    let scenario = await scenario(showing: 0)
    scenario.harness.windowSystem.send(.focused(nil))
    await scenario.runUntilQuiet()
    scenario.harness.windowSystem.failingFocus = [WindowID(2)]
    #expect(
      await scenario.command("window focus next-tab")
        == .error("cannot focus window 2: fake refusal"))
    #expect(scenario.harness.windowSystem.selectTabCalls.isEmpty)
  }

  @Test func aRefusedTabIsAnError() async {
    let scenario = await scenario(showing: 0)
    scenario.harness.windowSystem.failingSelectTab = [WindowID(2)]
    #expect(
      await scenario.command("window focus next-tab")
        == .error("cannot show tab 2 of window 2: fake refusal"))
  }
}
