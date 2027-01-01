import ErwinCore
import ErwinProtocol
import ErwinTestSupport
import Testing

/// `window focus` and `window move` with `left` and `right`.
@Suite("Left and right")
@MainActor
struct SideScenarios {
  private static let none = Response.message("there is no window on that side")

  // MARK: - In tall: 1 on the left, 2 above 3 on the right

  private func tall() async -> Scenario {
    let scenario = await Scenario(workspaces: [1: [1, 2, 3]])
    await scenario.focus(3)
    return scenario
  }

  @Test func theFocusGoesThereAndBackToTheWindowItCameFrom() async {
    let scenario = await tall()
    await scenario.command("window focus left")
    #expect(scenario.focused == 1)
    #expect(await scenario.command("window focus left") == Self.none)
    await scenario.command("window focus right")
    #expect(scenario.focused == 3)
  }

  @Test func aMoveTradesPlacesWithTheWindowThere() async {
    let scenario = await tall()
    await scenario.command("window move left")
    await scenario.runUntilQuiet()
    #expect(scenario.frame(of: 3) == scenario.rect(.leftHalf))
    #expect(scenario.frame(of: 1) == scenario.rect(.rightBottom))
  }

  @Test func aMoveWithNoWindowThereChangesNothing() async {
    let scenario = await tall()
    scenario.windowSystem.clearRecordedCalls()
    #expect(
      await scenario.command("window move right")
        == .message("there is nowhere to go on that side"))
    #expect(scenario.windowSystem.moves.isEmpty)
  }

  @Test func inFullNothingLiesBeside() async {
    let scenario = await Scenario(workspaces: [1: [1, 2]], layout: .full)
    #expect(await scenario.command("window focus right") == Self.none)
  }

  // MARK: - Floating windows

  @Test func inFloatTheFocusGoesByWhereTheWindowsAre() async {
    let scenario = await Scenario(workspaces: [1: [1, 2]])
    await scenario.command("layout set float")
    await scenario.focus(1)
    await scenario.command("window focus right")
    #expect(scenario.focused == 2)
    #expect(await scenario.command("window move left") == .message("the focused window floats"))
  }

  @Test func fromAFloatedWindowTheTiledOneBehindItCounts() async {
    let scenario = await tall()
    await scenario.command("window float on")
    await scenario.runUntilQuiet()
    await scenario.focus(2)
    await scenario.focus(3)
    await scenario.command("window focus left")
    #expect(scenario.focused == 1)
  }

  // MARK: - In pages: 1 above 2 and 3 above 4 on the first page, 5 on the second

  private func pages() async -> Scenario {
    let scenario = await Scenario(workspaces: [1: [1, 2, 3, 4, 5]], layout: .pages)
    await scenario.focus(2)
    await scenario.focus(4)
    return scenario
  }

  @Test func theFocusGoesToTheWindowLastUsedInTheColumnThere() async {
    let scenario = await pages()
    await scenario.command("window focus left")
    #expect(scenario.focused == 2)
    await scenario.command("window focus right")
    #expect(scenario.focused == 4)
  }

  @Test func pastThePagesEdgeItTurnsThePage() async {
    let scenario = await pages()
    await scenario.command("window focus right")
    #expect(scenario.focused == 5)
    #expect(scenario.frame(of: 5) == scenario.rect(.full))
    #expect(await scenario.command("window focus right") == Self.none)
    await scenario.command("window focus left")
    #expect(scenario.focused == 4)
  }

  @Test func aMovePastTheEdgeTakesTheWindowToTheNextPageAndBack() async {
    let scenario = await pages()
    await scenario.command("window move right")
    await scenario.runUntilQuiet()
    #expect(scenario.frame(of: 4) == scenario.rect(.leftHalf))
    #expect(scenario.frame(of: 5) == scenario.rect(.rightHalf))
    #expect(scenario.isParked(3))
    await scenario.command("window move left")
    await scenario.runUntilQuiet()
    #expect(scenario.frame(of: 4) == scenario.rect(.rightBottom))
    #expect(scenario.isParked(5))
  }

  @Test func aSwapPastTheEdgeGoesOverAloneAndStopsAtTheEnd() async {
    let scenario = await pages()
    await scenario.command("window swap next")
    await scenario.runUntilQuiet()
    #expect(scenario.frame(of: 4) == scenario.rect(.leftHalf))
    await scenario.command("window swap next")
    await scenario.runUntilQuiet()
    #expect(scenario.frame(of: 4) == scenario.rect(.rightHalf))
    #expect(
      await scenario.command("window swap next")
        == .message("there is nowhere to go on that side"))
  }

  // MARK: - In strip

  @Test func inTheStripBothReachAColumnOutOfView() async {
    let scenario = await Scenario(workspaces: [1: [1, 2, 3, 4]], layout: .strip)
    await scenario.focus(2)
    await scenario.command("window focus right")
    await scenario.runUntilQuiet()
    #expect(scenario.focused == 3)
    #expect(!scenario.isParked(3))
    await scenario.command("window move right")
    await scenario.runUntilQuiet()
    await scenario.command("window focus left")
    #expect(scenario.focused == 4, "3 traded places with 4")
  }
}
