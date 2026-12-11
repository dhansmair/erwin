import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

@Suite("State saving: the workspaces are written down while erwin runs")
@MainActor
struct StateSavingScenarios {
  private func workspace(of id: UInt32, in saved: SavedState?) -> Int? {
    saved?.numberedWorkspaces.first { $0.workspace.windows.contains(WindowID(id)) }?.number
  }

  @Test func aChangeIsWrittenDownOnceThingsAreQuiet() async {
    let scenario = await Scenario(openAtStart: spread([1, 2, 3]), savesState: true)
    await scenario.focus(3)
    await scenario.command("window move-to-workspace next")
    #expect(workspace(of: 3, in: scenario.stateStore.saved.last) == 2)
  }

  @Test func whatDidNotChangeIsNotWrittenAgain() async {
    let scenario = await Scenario(openAtStart: spread([1, 2]), savesState: true)
    await scenario.command("layout set full")
    let writes = scenario.stateStore.saved.count
    await scenario.command("layout set full")
    #expect(scenario.stateStore.saved.count == writes)
  }

  @Test func aSlideIsWrittenDownOnlyOnceItEnds() async {
    let scenario = await Scenario(
      openAtStart: spread([1, 2]), animates: true, slide: .seconds(3),
      frameInterval: .milliseconds(16), savesState: true)
    let writes = scenario.stateStore.saved.count
    await scenario.start("workspace focus next")
    await scenario.wait(.milliseconds(2_500))
    #expect(scenario.stateStore.saved.count == writes, "the write fell due mid-slide")
    await scenario.runUntilQuiet()
    #expect(scenario.stateStore.saved.count == writes + 1)
  }

  // A Scenario has no screen lock to turn on.
  @Test func nothingIsWrittenWhileTheScreenIsLocked() async {
    let clock = TestClock()
    let store = FakeStateStore()
    let harness = ManagerHarness(windows: spread([1, 2]), clock: clock, stateStore: store)
    clock.advance(by: StateSaving.delay)
    await settle()
    let writes = store.saved.count
    harness.screenLock.isLocked = true
    _ = harness.manager.setLayout(.set(.full))
    clock.advance(by: StateSaving.delay)
    await settle()
    #expect(store.saved.count == writes)
    harness.screenLock.isLocked = false
    clock.advance(by: StateSaving.delay)
    await settle()
    #expect(store.saved.count == writes + 1, "the write follows the unlock")
  }

  @Test func aWriteThatFailedIsNotTakenForWritten() async {
    let scenario = await Scenario(openAtStart: spread([1, 2]), savesState: true)
    scenario.stateStore.isWritable = false
    await scenario.command("layout set full")
    scenario.stateStore.isWritable = true
    let writes = scenario.stateStore.saved.count
    await scenario.command("layout set full")
    #expect(scenario.stateStore.saved.count == writes + 1)
  }

  @Test func aStopWritesEvenWhatWasWrittenBefore() async {
    let scenario = await Scenario(openAtStart: spread([1, 2]), savesState: true)
    let writes = scenario.stateStore.saved.count
    await scenario.stop()
    #expect(scenario.stateStore.saved.count == writes + 1, "the file says when erwind stopped")
  }

  @Test func anErwindWaitingForPermissionWritesNothing() async {
    let scenario = await Scenario(openAtStart: spread([1, 2]), savesState: true)
    let next = await scenario.restart(gate: FakeGate(isTrusted: false))
    #expect(next.stateStore.saved.isEmpty)
    await next.grantPermission()
    #expect(!next.stateStore.saved.isEmpty)
  }
}
