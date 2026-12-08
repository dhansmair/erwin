import CoreGraphics
import ErwinCore
import ErwinTestSupport
import Testing

/// `window move-to-workspace prev|next --within all` past the end of a display's row. The laptop (`main`,
/// display 1, workspaces 1 to 4) shows workspace 4 with windows 1 and 2; the external display
/// (`secondary`, display 2, workspaces 5 to 8) shows workspace 5 with windows 3 and 4.
@Suite("Several displays: erwin window move-to-workspace prev|next --within")
@MainActor
struct CrossDisplayStepScenarios {
  private func scenario() async -> Scenario {
    await Scenario(
      displays: [FakeDisplays.main, FakeDisplays.secondary], workspaces: [4: [1, 2], 5: [3, 4]],
      showing: [4, 5])
  }

  @Test func withoutWithinNextWrapsAroundTheDisplaysRow() async {
    let scenario = await scenario()
    await scenario.focus(2)
    #expect(
      await scenario.command("window move-to-workspace next") == .message("moved to workspace 1"))
    #expect(scenario.workspaces[2] == 1)
    #expect(scenario.focusedDisplay == 1)
  }

  @Test func nextFromTheLastWorkspaceOfADisplayGoesToTheFirstOfTheNext() async {
    let scenario = await scenario()
    await scenario.focus(2)
    #expect(
      await scenario.command("window move-to-workspace next --within all")
        == .message("moved to workspace 5"))
    #expect(scenario.workspaces[2] == 5)
    #expect(scenario.rect(.full, display: 2).contains(scenario.frame(of: 2) ?? .zero))
    #expect(scenario.frame(of: 1) == scenario.rect(.full), "window 1 fills the laptop alone")
    #expect(scenario.focusedDisplay == 1)
  }

  @Test func prevFromTheFirstWorkspaceOfADisplayGoesToTheLastOfThePrevious() async {
    let scenario = await scenario()
    await scenario.focus(3)
    #expect(
      await scenario.command("window move-to-workspace prev --follow --within all")
        == .message("moved to workspace 4"))
    #expect(scenario.workspaces[3] == 4)
    #expect(scenario.focusedDisplay == 1)
    #expect(scenario.windowSystem.focusCalls.last == WindowID(3))
  }

  @Test func nextFromTheLastWorkspaceOfTheLastDisplayWrapsToTheFirst() async {
    let scenario = await Scenario(
      displays: [FakeDisplays.main, FakeDisplays.secondary], workspaces: [1: [1, 2], 8: [3]],
      showing: [1, 8])
    await scenario.focus(3)
    #expect(
      await scenario.command("window move-to-workspace next --within all")
        == .message("moved to workspace 1"))
    #expect(scenario.workspaces[3] == 1)
  }
}
