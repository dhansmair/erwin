import CoreGraphics
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

@Suite("Stop and start: the workspaces come back")
@MainActor
struct StopAndStartScenarios {
  /// Windows 1 and 2 on workspace 1 in the full layout, window 3 on workspace 2, and workspace 1
  /// on screen.
  private func arranged() async -> Scenario {
    let scenario = await Scenario(openAtStart: spread([1, 2, 3]), savesState: true)
    await scenario.focus(3)
    await scenario.command("window move-to-workspace next")
    await scenario.command("layout set full")
    return scenario
  }

  @Test func aStartAfterAStopCarriesOnWithTheWorkspaces() async {
    let next = await arranged().stopAndStart()
    #expect(next.workspaces == [1: 1, 2: 1, 3: 2])
    #expect(next.isParked(3), "the window put back on screen is parked again")
    #expect(await next.command("layout next") == .message("layout tall"), "the layout survived")
  }

  @Test func aStopKeepsTheWorkspaces() async {
    let scenario = await arranged()
    let saved = scenario.harness.manager.stop()
    #expect(saved != nil)
    #expect(scenario.stateStore.saved.last == saved)
  }

  @Test func aRestartKeepsTheWorkspaces() async {
    let scenario = await arranged()
    let saved = scenario.harness.manager.handOver()
    #expect(saved != nil)
    #expect(scenario.stateStore.saved.last == saved)
  }

  /// An erwind stopped while it waited for the permission writes back what it was handed, so a
  /// start after it still has the workspaces.
  @Test func aStopWhileWaitingForPermissionKeepsTheWorkspacesForTheNextStart() async {
    let scenario = await arranged()
    let waiting = await scenario.restart(gate: FakeGate(isTrusted: false))
    let next = await waiting.stopAndStart()
    #expect(next.workspaces == [1: 1, 2: 1, 3: 2])
  }
}
