import CoreGraphics
import ErwinCore
import ErwinTestSupport
import Testing

/// `workspace focus prev|next --within`. The laptop (`main`, display 1, workspaces 1 to 4) shows
/// workspace 4 with window 1; the external display (`secondary`, display 2, workspaces 5 to 8)
/// holds window 2 on workspace 5 and window 3 on workspace 7.
@Suite("Several displays: erwin workspace focus prev|next --within")
@MainActor
struct WorkspaceFocusWithinScenarios {
  private func scenario(showing external: Int = 5) async -> Scenario {
    await Scenario(
      displays: [FakeDisplays.main, FakeDisplays.secondary],
      workspaces: [4: [1], 5: [2], 7: [3]], showing: [4, external])
  }

  @Test func withoutWithinNextWrapsAroundTheFocusedDisplaysRow() async {
    let scenario = await scenario()
    await scenario.focus(1)
    #expect(await scenario.command("workspace focus next") == .message("workspace 1"))
    #expect(scenario.shown == [1, 5])
    #expect(scenario.focusedDisplay == 1)
  }

  @Test func nextWithinAllFocusesTheNextDisplayShowingIt() async {
    let scenario = await scenario()
    await scenario.focus(1)
    #expect(await scenario.command("workspace focus next --within all") == .message("workspace 5"))
    #expect(scenario.shown == [4, 5], "nothing moves")
    #expect(scenario.focusedDisplay == 2)
    #expect(scenario.focused == 2)
    #expect(scenario.frame(of: 1) == scenario.rect(.full))
  }

  @Test func nextWithinAllShowsItOnTheNextDisplay() async {
    let scenario = await scenario(showing: 7)
    await scenario.focus(1)
    #expect(await scenario.command("workspace focus next --within all") == .message("workspace 5"))
    #expect(scenario.shown == [4, 5])
    #expect(scenario.focusedDisplay == 2)
    #expect(scenario.frame(of: 2) == scenario.rect(.full, display: 2))
    #expect(scenario.isParked(3))
    #expect(scenario.focused == 2)
  }

  @Test func prevWithinAllGoesBackToThePreviousDisplay() async {
    let scenario = await scenario()
    await scenario.focus(2)
    #expect(await scenario.command("workspace focus prev --within all") == .message("workspace 4"))
    #expect(scenario.shown == [4, 5])
    #expect(scenario.focusedDisplay == 1)
    #expect(scenario.focused == 1)
  }

  @Test func nextWithinAllFromTheLastDisplayWrapsToTheFirst() async {
    let scenario = await Scenario(
      displays: [FakeDisplays.main, FakeDisplays.secondary], workspaces: [1: [1], 8: [3]],
      showing: [2, 8])
    await scenario.focus(3)
    #expect(await scenario.command("workspace focus next --within all") == .message("workspace 1"))
    #expect(scenario.shown == [1, 8])
    #expect(scenario.focusedDisplay == 1)
    #expect(scenario.frame(of: 1) == scenario.rect(.full))
  }
}
