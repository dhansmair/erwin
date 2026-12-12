import CoreGraphics
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

@Suite("Restart: after the Mac restarted")
@MainActor
struct RestartAcrossBootScenarios {
  private func windows(_ apps: [UInt32: String]) -> [WindowInfo] {
    apps.sorted { $0.key < $1.key }.enumerated().map { index, entry in
      makeWindow(
        id: entry.key, bundleID: entry.value, frame: ManagerHarness.originalFrame(index: index))
    }
  }

  /// Window 1 (app a) on workspace 1, window 2 (app b) on workspace 2, windows 3 and 4 (both app
  /// c) on workspace 3.
  private func arranged() async -> Scenario {
    let scenario = await Scenario(
      openAtStart: windows([1: "a", 2: "b", 3: "c", 4: "c"]))
    await scenario.focus(2)
    await scenario.command("window move-to-workspace 2")
    await scenario.focus(3)
    await scenario.command("window move-to-workspace 3")
    await scenario.focus(4)
    await scenario.command("window move-to-workspace 3")
    return scenario
  }

  @Test func anAppWithOneWindowFindsItsWorkspaceUnderANewID() async {
    let next = await arranged().restart(
      afterRebootWith: windows([11: "a", 12: "b", 13: "c", 14: "c"]))
    #expect(next.workspaces[11] == 1)
    #expect(next.workspaces[12] == 2)
  }

  @Test func anAppWithTwoWindowsIsTiledAsNew() async {
    let next = await arranged().restart(
      afterRebootWith: windows([11: "a", 12: "b", 13: "c", 14: "c"]))
    #expect(next.workspaces[13] == 1)
    #expect(next.workspaces[14] == 1)
  }

  @Test func aWindowWithAnIDOfTheOldBootIsNotTakenForTheOldWindow() async {
    // Window 2 now belongs to another app than the one that had the ID before the restart.
    let next = await arranged().restart(afterRebootWith: windows([2: "d", 12: "b"]))
    #expect(next.workspaces[2] == 1)
    #expect(next.workspaces[12] == 2)
  }
}

extension RestartAcrossBootScenarios {
  // The store stamps what it writes with this boot, which would make another boot's window IDs
  // look like this one's.
  @Test func aStateFromAnotherBootWaitingForPermissionIsNotWrittenAgain() async {
    let saved = await arranged().harness.manager.handOver()
    let store = FakeStateStore()
    let harness = ManagerHarness(
      windows: [], gate: FakeGate(isTrusted: false), restoring: saved, savedInThisBoot: false,
      stateStore: store)
    #expect(harness.manager.handOver() == nil)
    #expect(store.saved.isEmpty)
  }
}

extension RestartAcrossBootScenarios {
  @Test func anAppThatOpensItsWindowLaterFindsItsWorkspace() async {
    let next = await arranged().restart(afterRebootWith: windows([11: "a"]))
    await next.open(makeWindow(id: 12, bundleID: "b"))
    #expect(next.workspaces[11] == 1)
    #expect(next.workspaces[12] == 2)
  }

  @Test func afterThreeMinutesAWindowOfTheAppIsNew() async {
    let next = await arranged().restart(afterRebootWith: windows([11: "a"]))
    await next.wait(.seconds(181))
    await next.open(makeWindow(id: 12, bundleID: "b"))
    #expect(next.workspaces[12] == 1, "tiled on the workspace on screen")
  }

  @Test func theWaitByAppEndsBeyondWhatAScenarioRunsByItself() {
    #expect(WindowManager.appSlotLifetime > Scenario.quietHorizon)
  }

  @Test func theStartSaysWhatItTookOver() async {
    let next = await arranged().restart(afterRebootWith: windows([11: "a"]))
    #expect(
      next.notifier.startSummaries
        == ["Restored 1 workspace, 1 window (1 matched by app, 1 waiting)"])
  }
}
