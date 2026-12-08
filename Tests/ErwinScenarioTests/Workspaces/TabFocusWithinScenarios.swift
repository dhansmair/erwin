import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// `window focus next-tab|prev-tab --within`, with the default config: the tab walk itself
/// crosses, without `focus.tabs = "within"`. The laptop (display 1, workspaces 1 to 4) shows
/// workspace 1 with windows 1 and 2, workspace 3 holds windows 3 and 4, and 2 and 4 are empty; the
/// external display (display 2, workspaces 5 to 8) shows workspace 5 with window 5.
@Suite("Workspaces: erwin window focus next-tab|prev-tab --within")
@MainActor
struct TabFocusWithinScenarios {
  private func scenario() async -> Scenario {
    await Scenario(
      displays: [FakeDisplays.main, FakeDisplays.secondary],
      workspaces: [1: [1, 2], 3: [3, 4], 5: [5]], showing: [1, 5])
  }

  @Test func withoutWithinTheLastTabWrapsAroundTheWorkspace() async {
    let scenario = await scenario()
    await scenario.focus(2)
    scenario.harness.windowSystem.tabs[WindowID(2)] = TabPosition(index: 1, count: 2)
    #expect(await scenario.command("window focus next-tab") == .ok)
    #expect(scenario.shown == [1, 5])
    #expect(scenario.focused == 1)
  }

  @Test func pastTheLastTabNextTabEntersTheNextWorkspaceAtItsFirstTab() async {
    let scenario = await scenario()
    let windowSystem = scenario.harness.windowSystem
    await scenario.focus(2)
    windowSystem.tabs[WindowID(2)] = TabPosition(index: 1, count: 2)
    windowSystem.tabs[WindowID(3)] = TabPosition(index: 1, count: 2)
    windowSystem.clearRecordedCalls()
    #expect(await scenario.command("window focus next-tab --within display") == .ok)
    #expect(scenario.shown == [3, 5], "workspace 2 is empty and skipped")
    #expect(windowSystem.focusCalls.last == WindowID(3))
    #expect(windowSystem.selectTabCalls == [FakeWindowSystem.TabSelection(WindowID(3), 0)])
  }

  @Test func beforeTheFirstTabPrevTabEntersThePreviousWorkspaceAtItsLastTab() async {
    let scenario = await scenario()
    let windowSystem = scenario.harness.windowSystem
    await scenario.focus(1)
    windowSystem.tabs[WindowID(1)] = TabPosition(index: 0, count: 2)
    windowSystem.tabs[WindowID(4)] = TabPosition(index: 0, count: 3)
    windowSystem.clearRecordedCalls()
    #expect(await scenario.command("window focus prev-tab --within display") == .ok)
    #expect(scenario.shown == [3, 5], "around the row, past the empty workspace 4")
    #expect(windowSystem.focusCalls.last == WindowID(4))
    #expect(windowSystem.selectTabCalls == [FakeWindowSystem.TabSelection(WindowID(4), 2)])
  }

  @Test func withinAGroupTheScopeChangesNothing() async {
    let scenario = await scenario()
    let windowSystem = scenario.harness.windowSystem
    await scenario.focus(2)
    windowSystem.tabs[WindowID(2)] = TabPosition(index: 0, count: 2)
    windowSystem.clearRecordedCalls()
    #expect(await scenario.command("window focus next-tab --within display") == .ok)
    #expect(scenario.shown == [1, 5])
    #expect(windowSystem.selectTabCalls == [FakeWindowSystem.TabSelection(WindowID(2), 1)])
  }

  @Test func withinAllTheLastTabOfTheDisplayGoesOnToTheNextDisplayAtItsFirstTab() async {
    let scenario = await scenario()
    let windowSystem = scenario.harness.windowSystem
    await scenario.command("workspace focus 3")
    await scenario.focus(4)
    windowSystem.tabs[WindowID(4)] = TabPosition(index: 1, count: 2)
    windowSystem.tabs[WindowID(5)] = TabPosition(index: 1, count: 2)
    windowSystem.clearRecordedCalls()
    #expect(await scenario.command("window focus next-tab --within all") == .ok)
    #expect(scenario.shown == [3, 5])
    #expect(scenario.focusedDisplay == 2)
    #expect(windowSystem.focusCalls.last == WindowID(5))
    #expect(windowSystem.selectTabCalls == [FakeWindowSystem.TabSelection(WindowID(5), 0)])
  }

  @Test func withinAllTheFirstTabOfTheFirstDisplayGoesBackToTheLastDisplayAtItsLastTab() async {
    let scenario = await scenario()
    let windowSystem = scenario.harness.windowSystem
    await scenario.focus(1)
    windowSystem.tabs[WindowID(1)] = TabPosition(index: 0, count: 2)
    windowSystem.tabs[WindowID(5)] = TabPosition(index: 0, count: 3)
    windowSystem.clearRecordedCalls()
    #expect(await scenario.command("window focus prev-tab --within all") == .ok)
    #expect(scenario.shown == [1, 5])
    #expect(scenario.focusedDisplay == 2)
    #expect(windowSystem.focusCalls.last == WindowID(5))
    #expect(windowSystem.selectTabCalls == [FakeWindowSystem.TabSelection(WindowID(5), 2)])
  }
}
