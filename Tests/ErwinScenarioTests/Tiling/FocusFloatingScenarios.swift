import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// `window focus next` and `prev` walk floated windows in their place in the list, unless
/// `focus.floating = "skip"`; `window swap` never does. Window 2 floats between 1 and 3.
@Suite("Tiling: focus walking floated windows")
@MainActor
struct FocusFloatingScenarios {
  private func scenario(_ floating: FocusFloating = .within) async -> Scenario {
    let scenario = await Scenario(
      workspaces: [1: [1, 2, 3]], config: Config(focus: Config.Focus(floating: floating)))
    await scenario.focus(2)
    await scenario.command("window float on")
    await scenario.focus(1)
    scenario.harness.windowSystem.clearRecordedCalls()
    return scenario
  }

  private func isFloated(_ id: UInt32, in scenario: Scenario) -> Bool {
    scenario.windowList.first { $0.id == WindowID(id) }?.isFloated == true
  }

  @Test func focusNextReachesTheFloatedWindowThenGoesOn() async {
    let scenario = await scenario()
    await scenario.command("window focus next")
    #expect(scenario.harness.windowSystem.focusCalls == [WindowID(2)])
    await scenario.focus(2)
    await scenario.command("window focus next")
    #expect(scenario.harness.windowSystem.focusCalls == [WindowID(2), WindowID(3)])
  }

  @Test func skippingFloatingFocusNextGoesByIt() async {
    let scenario = await scenario(.skip)
    await scenario.command("window focus next")
    #expect(scenario.harness.windowSystem.focusCalls == [WindowID(3)])
  }

  @Test func swapGoesByTheFloatedWindow() async {
    let scenario = await scenario()
    #expect(await scenario.command("window swap next") == .ok)
    #expect(scenario.list(1) == [3, 1])
  }

  @Test func theFloatLayoutWalksEveryWindowAndKeepsWhichOneTheUserFloated() async {
    let scenario = await scenario()
    await scenario.command("layout set float")
    await scenario.command("window focus prev")
    #expect(scenario.harness.windowSystem.focusCalls == [WindowID(3)])
    await scenario.focus(3)
    await scenario.command("window focus prev")
    #expect(scenario.harness.windowSystem.focusCalls == [WindowID(3), WindowID(2)])
    await scenario.command("layout set tall")
    #expect(scenario.list(1) == [1, 3])
    #expect(isFloated(2, in: scenario))
    #expect(!isFloated(1, in: scenario) && !isFloated(3, in: scenario))
  }
}
