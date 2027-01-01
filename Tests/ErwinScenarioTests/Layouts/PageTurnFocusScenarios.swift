import ErwinCore
import ErwinTestSupport
import Testing

/// Which window has the focus once a swipe turned the page: windows 1 to 4 on the first page, 5
/// and 6 on the second.
@Suite("Pages layout: the focus on a turned page")
@MainActor
struct PageTurnFocusScenarios {
  private func scenario() async -> Scenario {
    let scenario = await Scenario(workspaces: [1: [1, 2, 3, 4, 5, 6]], layout: .pages)
    await scenario.focus(2)
    await scenario.focus(6)
    return scenario
  }

  @Test func aSwipeFocusesTheWindowLastUsedOnThePage() async {
    let scenario = await scenario()
    await scenario.swipe(.right)
    #expect(scenario.focused == 2)
    await scenario.swipe(.left)
    #expect(scenario.focused == 6)
  }

  @Test func aRestartKeepsIt() async {
    let next = await scenario().restart()
    await next.swipe(.right)
    #expect(next.focused == 2)
  }
}
