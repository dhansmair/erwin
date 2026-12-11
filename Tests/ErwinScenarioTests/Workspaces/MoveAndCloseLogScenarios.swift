import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// A window moved to another workspace or display by command, and a window that closes, say so
/// in the log at `info`, so where a window went can be read back afterwards.
@Suite("Workspaces: the log of moves and closes")
@MainActor
struct MoveAndCloseLogScenarios {
  @Test(arguments: [("", ""), (" --follow", ", following")])
  func aMoveToAnotherWorkspaceNamesTheWindowAndBothWorkspaces(
    follow: String, logged: String
  ) async {
    let scenario = await Scenario(workspaces: [1: [1, 2]])
    await scenario.command("config set log.level info")
    await scenario.focus(2)
    await scenario.command("window move-to-workspace 3\(follow)")
    #expect(scenario.logged("window moving to workspace - #2 (App) - from 1 to 3\(logged)"))
  }

  @Test func aMoveToAnotherDisplayNamesTheWindowBothDisplaysAndTheWorkspace() async {
    let scenario = await Scenario(
      displays: [FakeDisplays.main, FakeDisplays.right], workspaces: [1: [1, 2], 5: [3]])
    await scenario.command("config set log.level info")
    await scenario.focus(2)
    await scenario.command("window move-to-display next")
    #expect(
      scenario.logged("window moving to display - #2 (App) - from 1 to 2, onto workspace 5"))
  }

  @Test func aWindowThatClosesIsNamed() async {
    let scenario = await Scenario(workspaces: [1: [1, 2]])
    await scenario.command("config set log.level info")
    await scenario.close(2)
    #expect(scenario.logged("window closed - #2 (App)"))
  }
}
