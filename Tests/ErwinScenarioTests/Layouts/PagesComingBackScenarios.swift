import CoreGraphics
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// 1 to 4 share the first page and 5 to 7 the second, in view.
@Suite("Pages layout: windows that come back")
@MainActor
struct PagesComingBackScenarios {
  private func twoPages() async -> Scenario {
    let scenario = await Scenario(workspaces: [1: [1], 2: []], layout: .pages)
    for id: UInt32 in 2...7 {
      await scenario.open(makeWindow(id: id))
      await scenario.focus(id)
    }
    return scenario
  }

  private func frames(_ scenario: Scenario) -> [CGRect?] {
    (1...7).map { scenario.frame(of: $0) }
  }

  private func setHidden(_ isHidden: Bool, _ ids: [UInt32], in scenario: Scenario) async {
    let indices = scenario.windowSystem.windows.indices.filter {
      ids.contains(scenario.windowSystem.windows[$0].id.rawValue)
    }
    for index in indices { scenario.windowSystem.windows[index].isHidden = isHidden }
    scenario.windowSystem.send(.updatedTogether(indices.map { scenario.windowSystem.windows[$0] }))
    await scenario.runUntilQuiet()
  }

  @Test(arguments: [[5, 6], [2, 5], [1, 3, 5, 7], [5, 6, 7]] as [[UInt32]])
  func aHiddenAppComesBackToItsPages(app: [UInt32]) async {
    let scenario = await twoPages()
    let before = frames(scenario)
    await setHidden(true, app, in: scenario)
    await setHidden(false, app, in: scenario)
    await scenario.focus(7)
    #expect(frames(scenario) == before)
  }

  @Test func anAppHiddenDuringARestartComesBackToItsPages() async {
    let scenario = await twoPages()
    let before = frames(scenario)
    await setHidden(true, [2, 5], in: scenario)
    let next = await scenario.restart()
    await setHidden(false, [2, 5], in: next)
    await next.focus(7)
    #expect(frames(next) == before)
  }

  @Test func aFloatedWindowIsTiledAgainOnItsPage() async {
    let scenario = await twoPages()
    await scenario.focus(5)
    let before = frames(scenario)
    await scenario.command("window float on")
    await scenario.command("window float off")
    #expect(frames(scenario) == before)
  }

  @Test func aWindowSentAwayAndBackTakesItsPlaceOnThePage() async {
    let scenario = await twoPages()
    await scenario.focus(5)
    let before = frames(scenario)
    await scenario.command("window move-to-workspace 2 --follow")
    await scenario.command("window move-to-workspace 1 --follow")
    #expect(frames(scenario) == before)
  }
}
