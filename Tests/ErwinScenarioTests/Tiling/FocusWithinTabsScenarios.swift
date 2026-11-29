import ErwinConfig
import ErwinCore
import ErwinProtocol
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// `focus.tabs = "within"`: `window focus next` and `prev` walk tabs as `next-tab` and `prev-tab`
/// do. Window 2 is a tab group of three, between windows 1 and 3.
@Suite("Tiling: focus walking tabs")
@MainActor
struct FocusWithinTabsScenarios {
  private func scenario(_ tabs: FocusTabs, showing tab: Int) async -> Scenario {
    let scenario = await Scenario(
      workspaces: [1: [1, 2, 3]], config: Config(focus: Config.Focus(tabs: tabs)))
    await scenario.focus(2)
    scenario.harness.windowSystem.tabs[WindowID(2)] = TabPosition(index: tab, count: 3)
    scenario.harness.windowSystem.clearRecordedCalls()
    return scenario
  }

  @Test(arguments: [("next", 2), ("prev", 0)])
  func withinAGroupTheNextOrPreviousTabIsShown(target: String, tab: Int) async {
    let scenario = await scenario(.within, showing: 1)
    #expect(await scenario.command("window focus \(target)") == .ok)
    #expect(
      scenario.harness.windowSystem.selectTabCalls == [
        FakeWindowSystem.TabSelection(WindowID(2), tab)
      ])
    #expect(scenario.harness.windowSystem.focusCalls.isEmpty)
  }

  @Test(arguments: [("next", 2, UInt32(3)), ("prev", 0, 1)])
  func pastTheLastOrFirstTabTheNeighbourIsFocused(
    target: String, shown: Int, neighbour: UInt32
  ) async {
    let scenario = await scenario(.within, showing: shown)
    #expect(await scenario.command("window focus \(target)") == .ok)
    #expect(scenario.harness.windowSystem.focusCalls == [WindowID(neighbour)])
    #expect(scenario.harness.windowSystem.selectTabCalls.isEmpty)
  }

  /// As `next-tab` and `prev-tab` do, so the two ways can't drift apart.
  @Test(arguments: [("next", 2, UInt32(3), 0), ("prev", 0, 1, 3)])
  func aGroupMovedIntoShowsItsFirstOrLastTab(
    target: String, shown: Int, neighbour: UInt32, tab: Int
  ) async {
    let scenario = await scenario(.within, showing: shown)
    let windowSystem = scenario.harness.windowSystem
    windowSystem.tabs[WindowID(neighbour)] = TabPosition(index: 2, count: 4)
    #expect(await scenario.command("window focus \(target)") == .ok)
    #expect(windowSystem.focusCalls == [WindowID(neighbour)])
    #expect(
      windowSystem.selectTabCalls == [FakeWindowSystem.TabSelection(WindowID(neighbour), tab)])
  }

  @Test func focusingTheFirstWindowLeavesTabsAlone() async {
    let scenario = await scenario(.within, showing: 1)
    #expect(await scenario.command("window focus master") == .ok)
    #expect(scenario.harness.windowSystem.focusCalls == [WindowID(1)])
    #expect(scenario.harness.windowSystem.selectTabCalls.isEmpty)
  }

  @Test func skippingTabsGoesFromWindowToWindow() async {
    let scenario = await scenario(.skip, showing: 1)
    #expect(await scenario.command("window focus next") == .ok)
    #expect(scenario.harness.windowSystem.focusCalls == [WindowID(3)])
    #expect(scenario.harness.windowSystem.selectTabCalls.isEmpty)
  }

  @Test func theSettingTakesEffectWhenSet() async {
    let scenario = await scenario(.skip, showing: 1)
    await scenario.command("config set focus.tabs within")
    #expect(scenario.config?.focus.tabs == .within)
    #expect(await scenario.command("window focus next") == .ok)
    #expect(
      scenario.harness.windowSystem.selectTabCalls == [
        FakeWindowSystem.TabSelection(WindowID(2), 2)
      ])
  }
}
