import Testing
import TylerConfig
import TylerCore
import TylerProtocol
import TylerTestSupport

@testable import TylerServer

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

  @Test func pastTheLastTabTheNextWindowIsFocused() async {
    let scenario = await scenario(.within, showing: 2)
    #expect(await scenario.command("window focus next") == .ok)
    #expect(scenario.harness.windowSystem.focusCalls == [WindowID(3)])
    #expect(scenario.harness.windowSystem.selectTabCalls.isEmpty)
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
