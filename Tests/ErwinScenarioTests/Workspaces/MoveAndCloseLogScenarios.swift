import CoreGraphics
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// A window moved to another workspace or display, by command or by a drop, and a window that
/// closes or becomes a tab, say so in the log at `info`, so where a window went can be read back
/// afterwards. A move that doesn't happen says nothing of the kind.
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

  @Test func aMoveToAWorkspaceOnAnotherDisplayNamesTheDisplay() async {
    let scenario = await Scenario(
      displays: [FakeDisplays.main, FakeDisplays.right], workspaces: [1: [1, 2], 5: [3]])
    await scenario.command("config set log.level info")
    await scenario.focus(2)
    await scenario.command("window move-to-workspace 5")
    #expect(scenario.logged("window moving to workspace - #2 (App) - from 1 to 5 on display 2"))
  }

  @Test func aRefusedMoveIsntLoggedAsAMove() async {
    let scenario = await Scenario(workspaces: [1: [1, 2]])
    await scenario.command("config set log.level info")
    await scenario.focus(2)
    let reply = await scenario.command("window move-to-workspace 1")
    #expect(reply == .message("already on workspace 1"))
    #expect(!scenario.logLines.contains { $0.contains("window moving") })
  }

  @Test func aDropOntoAnotherDisplayNamesTheWorkspace() async {
    let scenario = await Scenario(
      displays: [FakeDisplays.main, FakeDisplays.secondary], workspaces: [1: [1, 2], 5: [3, 4]])
    await scenario.command("config set log.level info")
    await scenario.focus(2)
    let size = scenario.frame(of: 2)?.size ?? .zero
    let over = CGPoint(x: 1500, y: -300)
    await scenario.pickUp(2, to: CGRect(origin: CGPoint(x: 1000, y: 100), size: size))
    await scenario.moveByHand(
      2, to: CGRect(origin: CGPoint(x: over.x - 400, y: over.y - 10), size: size))
    await scenario.dragPointer(to: over)
    await scenario.release(at: over)
    #expect(scenario.list(5) == [3, 4, 2])
    #expect(
      scenario.logged("window dropped - #2 (App) - onto workspace 5 on display 2 at 1500,-300"))
  }

  @Test func aWindowThatBecomesATabIsNamed() async {
    let scenario = await Scenario(workspaces: [1: [1, 2]])
    await scenario.command("config set log.level info")
    await scenario.mergeIntoTabGroup(2)
    #expect(scenario.logged("window became a tab - #2 (App)"))
  }

  @Test func aWindowErwindNeverKnewClosesQuietly() async {
    let scenario = await Scenario(workspaces: [1: [1]])
    await scenario.command("config set log.level info")
    scenario.windowSystem.send(.destroyed(WindowID(99)))
    await scenario.runUntilQuiet()
    #expect(!scenario.logLines.contains { $0.contains("window closed") })
  }
}
