import ErwinConfig
import ErwinCore
import ErwinProtocol
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// `window focus prev|next --within`. The laptop (display 1, workspaces 1 to 4) shows workspace 1
/// with windows 1 and 2, workspace 3 holds windows 3 and 4, and 2 and 4 are empty; the external
/// display (display 2, workspaces 5 to 8) shows workspace 5 with window 5.
@Suite("Workspaces: erwin window focus prev|next --within")
@MainActor
struct WindowFocusWithinScenarios {
  private func scenario(config: Config = Config()) async -> Scenario {
    await Scenario(
      displays: [FakeDisplays.main, FakeDisplays.secondary],
      workspaces: [1: [1, 2], 3: [3, 4], 5: [5]], showing: [1, 5], config: config)
  }

  @Test func withoutWithinNextWrapsAroundTheWorkspace() async {
    let scenario = await scenario()
    await scenario.focus(2)
    #expect(await scenario.command("window focus next") == .ok)
    #expect(scenario.focused == 1)
    #expect(scenario.shown == [1, 5])
  }

  @Test func pastTheLastWindowNextGoesOnToTheNextWorkspaceWithAWindow() async {
    let scenario = await scenario()
    await scenario.focus(2)
    #expect(await scenario.command("window focus next --within display") == .ok)
    #expect(scenario.shown == [3, 5], "workspace 2 is empty and skipped")
    #expect(scenario.focused == 3, "the first window there")
    #expect(scenario.isParked(1))
    #expect(scenario.focusedDisplay == 1)
  }

  @Test func beforeTheFirstWindowPrevEntersThePreviousWorkspaceAtItsLast() async {
    let scenario = await scenario()
    await scenario.focus(1)
    #expect(await scenario.command("window focus prev --within display") == .ok)
    #expect(scenario.shown == [3, 5], "around the row, past the empty workspace 4")
    #expect(scenario.focused == 4)
  }

  @Test func withinAllItGoesOnToTheNextDisplay() async {
    let scenario = await scenario()
    await scenario.command("workspace focus 3")
    await scenario.focus(4)
    #expect(await scenario.command("window focus next --within all") == .ok)
    #expect(scenario.shown == [3, 5])
    #expect(scenario.focusedDisplay == 2)
    #expect(scenario.focused == 5)
  }

  @Test func withinDisplayTheLastWindowOfTheRowWrapsToItsFirst() async {
    let scenario = await scenario()
    await scenario.command("workspace focus 3")
    await scenario.focus(4)
    #expect(await scenario.command("window focus next --within display") == .ok)
    #expect(scenario.shown == [1, 5])
    #expect(scenario.focusedDisplay == 1)
    #expect(scenario.focused == 1)
  }

  /// With `focus.tabs = "within"`, the walk crosses after the last tab of the last window, and
  /// the group it enters shows its first tab.
  @Test func withTabsItCrossesAfterTheLastTab() async {
    let scenario = await scenario(config: Config(focus: Config.Focus(tabs: .within)))
    let windowSystem = scenario.harness.windowSystem
    await scenario.focus(2)
    windowSystem.tabs[WindowID(2)] = TabPosition(index: 0, count: 2)
    windowSystem.tabs[WindowID(3)] = TabPosition(index: 1, count: 2)
    #expect(await scenario.command("window focus next --within display") == .ok)
    #expect(scenario.shown == [1, 5], "a tab of window 2 is left")
    windowSystem.tabs[WindowID(2)] = TabPosition(index: 1, count: 2)
    windowSystem.clearRecordedCalls()
    #expect(await scenario.command("window focus next --within display") == .ok)
    #expect(scenario.shown == [3, 5])
    #expect(windowSystem.focusCalls.last == WindowID(3))
    #expect(windowSystem.selectTabCalls == [FakeWindowSystem.TabSelection(WindowID(3), 0)])
  }

  /// A group whose window can't be focused keeps its tab, as within a workspace (#244): a tab
  /// selected in a window behind would switch silently.
  @Test func withTabsAGroupThatCantBeFocusedKeepsItsTab() async {
    let scenario = await scenario(config: Config(focus: Config.Focus(tabs: .within)))
    let windowSystem = scenario.harness.windowSystem
    await scenario.focus(2)
    windowSystem.tabs[WindowID(3)] = TabPosition(index: 1, count: 2)
    windowSystem.failingFocus = [WindowID(3)]
    windowSystem.clearRecordedCalls()

    #expect(
      await scenario.command("window focus next --within display")
        == .error("cannot focus window 3: fake refusal"))
    #expect(windowSystem.selectTabCalls.isEmpty)
  }

  /// A window that can't be focused is an error when the walk crosses, as within a workspace.
  @Test func aWindowEnteredThatCantBeFocusedIsAnError() async {
    let scenario = await scenario()
    await scenario.focus(2)
    scenario.harness.windowSystem.failingFocus = [WindowID(3)]

    #expect(
      await scenario.command("window focus next --within display")
        == .error("cannot focus window 3: fake refusal"))
    #expect(scenario.shown == [3, 5], "the workspace still comes into view")
  }
}
