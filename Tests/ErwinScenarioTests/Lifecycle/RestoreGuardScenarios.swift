import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

@Suite("Restore guard: a start that dies restoring isn't repeated")
@MainActor
struct RestoreGuardScenarios {
  @Test func aRestoreIsMarkedWhileItRuns() async {
    let scenario = await Scenario(openAtStart: spread([1, 2]))
    let next = await scenario.restart()
    #expect(next.restoreGuard.calls == [.starting, .finished])
  }

  @Test func aStartWithNothingToRestoreLeavesNoMark() async {
    let scenario = await Scenario(openAtStart: spread([1, 2]))
    #expect(scenario.restoreGuard.calls.isEmpty)
  }

  @Test func aStartWaitingForPermissionRestoresOnlyOnceGranted() async {
    let scenario = await Scenario(openAtStart: spread([1, 2]))
    let next = await scenario.restart(gate: FakeGate(isTrusted: false))
    #expect(next.restoreGuard.calls.isEmpty)
    await next.grantPermission()
    #expect(next.restoreGuard.calls == [.starting, .finished])
  }

  @Test func theUserIsToldWhyTheWorkspacesDidNotComeBack() async {
    let scenario = await Scenario(openAtStart: spread([1, 2]))
    scenario.harness.manager.restoreWasInterrupted()
    #expect(scenario.notifier.posted == [.restoreInterrupted])
  }
}
