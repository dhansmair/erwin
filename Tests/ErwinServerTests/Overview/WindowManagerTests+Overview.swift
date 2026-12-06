import ErwinProtocol
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// An erwind without an overview, which a `Scenario` always has.
@MainActor
@Suite("WindowManager: overview")
struct WindowManagerOverviewTests {
  @Test func withoutAnOverviewShowingItSaysSoAndDecidesNothing() {
    let harness = ManagerHarness([1, 2])
    harness.manager.logOutput.level = .info

    let response = harness.manager.setOverview(.show)

    #expect(response == .error(WindowManager.noOverview))
    #expect(!harness.logLines.all.contains { $0.contains("Screen Recording") })
  }
}
