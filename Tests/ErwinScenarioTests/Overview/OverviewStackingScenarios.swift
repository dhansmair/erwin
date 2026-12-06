import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// The overview stacks each card's windows as the window server stacks the windows (#228).
@Suite("Overview: the stacking")
@MainActor
struct OverviewStackingScenarios {
  @Test(arguments: [LayoutKind.float, .full])
  func eachCardStacksItsWindowsAsTheyAreOnScreen(layout: LayoutKind) async throws {
    let scenario = await Scenario(workspaces: [1: [1, 2, 3]], showing: [1], layout: layout)
    scenario.stacking.front = [2, 3, 1]

    await scenario.command("overview show")

    let card = try #require(scenario.overview.shown.last?.rows.first?.cards.first)
    #expect(card.windows.map(\.id) == [1, 3, 2].map(WindowID.init), "from the bottom up")
  }
}
