import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// The overview stacks each card's windows as the window server stacks the windows.
@Suite("Overview: the stacking")
@MainActor
struct OverviewStackingScenarios {
  private func makeScenario(layout: LayoutKind) async -> Scenario {
    var config = Config()
    config.gestures.bindings[.overview] = [.swipe3]
    let scenario = await Scenario(
      workspaces: [1: [1, 2, 3]], showing: [1], layout: layout, config: config)
    scenario.stacking.front = [2, 3, 1]
    return scenario
  }

  private static let bottomUp = [1, 3, 2].map(WindowID.init)

  @Test(arguments: [LayoutKind.float, .full])
  func showingItStacksEachCardsWindowsAsTheyAreOnScreen(layout: LayoutKind) async throws {
    let scenario = await makeScenario(layout: layout)

    await scenario.command("overview show")

    let card = try #require(scenario.overview.shown.last?.rows.first?.cards.first)
    #expect(card.windows.map(\.id) == Self.bottomUp)
  }

  @Test(arguments: [LayoutKind.float, .full])
  func aSwipeUpStacksEachCardsWindowsAsTheyAreOnScreen(layout: LayoutKind) async throws {
    let scenario = await makeScenario(layout: layout)

    await scenario.beginSwipe(.upward)

    let card = try #require(scenario.overview.prepared.last?.rows.first?.cards.first)
    #expect(card.windows.map(\.id) == Self.bottomUp)
  }
}
