import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// Pointing at a card in the overview (`Scenario.overview`): a clear move of the pointer selects
/// the card under it, and the overview closes into it, unless Esc cancels.
@Suite("Overview: selecting a card with the pointer")
@MainActor
struct OverviewSelectScenarios {
  private static var swiping: Config {
    var config = Config()
    config.gestures.bindings[.overview] = [.swipe3]
    return config
  }

  private func shownScenario(config: Config = Config()) async -> Scenario {
    let scenario = await Scenario.overview(config: config)
    await scenario.command("overview show")
    return scenario
  }

  private func middle(of number: Int, in scenario: Scenario) throws -> CGPoint {
    let scene = try #require(scenario.overview.shown.last)
    let card = try #require(scene.rows.flatMap(\.cards).first { $0.number == number })
    return CGPoint(x: card.frame.midX, y: card.frame.midY)
  }

  @Test func aClearMoveSelectsTheCardUnderThePointer() async throws {
    let scenario = await shownScenario()

    await scenario.movePointer(to: try middle(of: 2, in: scenario))

    #expect(scenario.overview.selected == [2])
    #expect(scenario.shown == [1, 5], "nothing switches before it closes")
  }

  @Test func aPointerRestingOnACardSelectsNothing() async throws {
    let scenario = await Scenario.overview()
    let opening = try await {
      await scenario.command("overview show")
      return try middle(of: 2, in: scenario)
    }()
    await scenario.command("overview hide")
    scenario.pointer.location = opening
    await scenario.command("overview show")

    await scenario.movePointer(to: CGPoint(x: opening.x + 10, y: opening.y))
    await scenario.command("overview hide")

    #expect(scenario.overview.selected.isEmpty)
    #expect(scenario.shown == [1, 5])
  }

  @Test func aSwipeDownClosesIntoTheSelectedCard() async throws {
    let scenario = await shownScenario(config: Self.swiping)
    await scenario.movePointer(to: try middle(of: 2, in: scenario))

    await scenario.swipe(.downward)

    #expect(scenario.overview.settled.last?.end == 0)
    #expect(!scenario.overview.isShown)
    #expect(scenario.shown == [2, 5])
    #expect(scenario.focused == 3)
  }

  @Test(arguments: ["overview hide", "overview toggle"])
  func hidingClosesIntoTheSelectedCard(command: String) async throws {
    let scenario = await shownScenario()
    await scenario.movePointer(to: try middle(of: 2, in: scenario))

    await scenario.command(command)

    #expect(scenario.overview.hidden == [2])
    #expect(scenario.shown == [2, 5])
    #expect(scenario.focused == 3)
  }

  /// Esc, or a click beside the cards, cancels: back to the current workspace.
  @Test func dismissingClosesIntoTheCurrentWorkspace() async throws {
    let scenario = await shownScenario()
    await scenario.movePointer(to: try middle(of: 2, in: scenario))

    scenario.overview.send(.dismissed)
    await scenario.runUntilQuiet()

    #expect(scenario.overview.hidden == [nil])
    #expect(scenario.shown == [1, 5])
    #expect(scenario.focused == 1)
  }

  /// Return closes as `overview hide` does: into the selected card, or the current workspace.
  @Test func returnClosesIntoTheSelectedCard() async throws {
    let scenario = await shownScenario()
    await scenario.movePointer(to: try middle(of: 2, in: scenario))

    scenario.overview.send(.confirmed)
    await scenario.runUntilQuiet()

    #expect(!scenario.overview.isShown)
    #expect(scenario.overview.hidden == [2])
    #expect(scenario.shown == [2, 5])
  }

  @Test func returnWithNothingSelectedClosesIntoTheCurrentWorkspace() async {
    let scenario = await shownScenario()

    scenario.overview.send(.confirmed)
    await scenario.runUntilQuiet()

    #expect(!scenario.overview.isShown)
    #expect(scenario.overview.hidden == [nil])
    #expect(scenario.shown == [1, 5])
    #expect(scenario.focused == 1)
  }

  @Test func selectingTheCurrentCardClosesIntoIt() async throws {
    let scenario = await shownScenario()
    await scenario.movePointer(to: try middle(of: 2, in: scenario))
    await scenario.movePointer(to: try middle(of: 1, in: scenario))

    await scenario.command("overview hide")

    #expect(scenario.overview.selected == [2, 1])
    #expect(scenario.overview.hidden == [1])
    #expect(scenario.shown == [1, 5])
    #expect(scenario.focused == 1)
  }

  /// As a click on it does, closing into the other display's current card gives that display
  /// the keys.
  @Test func selectingTheOtherDisplaysCurrentCardFocusesIt() async throws {
    let scenario = await shownScenario()
    await scenario.movePointer(to: try middle(of: 5, in: scenario))

    await scenario.command("overview hide")

    #expect(scenario.overview.hidden == [5])
    #expect(scenario.shown == [1, 5])
    #expect(scenario.focusedDisplay == 2)
    #expect(scenario.focused == 4)
  }

  @Test func betweenCardsTheSelectionStays() async throws {
    let scenario = await shownScenario()
    let second = try middle(of: 2, in: scenario)
    let third = try middle(of: 3, in: scenario)
    await scenario.movePointer(to: second)

    let between = CGPoint(x: (second.x + third.x) / 2, y: second.y)
    #expect(try #require(scenario.overview.shown.last).card(at: between) == nil)
    await scenario.movePointer(to: between)
    await scenario.command("overview hide")

    #expect(scenario.overview.selected == [2])
    #expect(scenario.shown == [2, 5])
  }

  /// A card on the other display is selected alone: the first display's border goes back to its
  /// current workspace, and only the selected card's display switches.
  @Test func aCardOnTheOtherDisplayIsSelectedAlone() async throws {
    let scenario = await shownScenario()
    await scenario.movePointer(to: try middle(of: 2, in: scenario))
    await scenario.movePointer(to: try middle(of: 6, in: scenario))

    await scenario.command("overview hide")

    #expect(scenario.overview.selected == [2, 6])
    #expect(scenario.shown == [1, 6])
  }

  /// A typed number or `workspace focus` switches at once and drops the selection; the pointer
  /// must move clearly again before it selects.
  @Test func aSwitchDropsTheSelection() async throws {
    let scenario = await shownScenario()
    let second = try middle(of: 2, in: scenario)
    await scenario.movePointer(to: second)

    await scenario.command("workspace focus 3")
    await scenario.movePointer(to: CGPoint(x: second.x + 10, y: second.y))
    await scenario.command("overview hide")

    #expect(scenario.overview.selected == [2])
    #expect(scenario.overview.hidden == [nil])
    #expect(scenario.shown == [3, 5])
  }

  /// One card is 0.3 trackpad widths; fingers moving left go to the next workspace.
  @Test func aSidewaysSwipeStartsFromTheSelectedCard() async throws {
    let scenario = await shownScenario()
    await scenario.movePointer(to: try middle(of: 2, in: scenario))

    await scenario.swipe(.left)

    #expect(scenario.overview.isShown)
    #expect(scenario.shown == [3, 5])
  }

  /// The pointer moving during a sideways swipe selects nothing, and after it the pointer must
  /// move clearly from where it went.
  @Test func aMoveDuringASidewaysSwipeCountsForTheReArm() async throws {
    let scenario = await shownScenario()
    let third = try middle(of: 3, in: scenario)

    scenario.pointer.swipe(.began)
    await scenario.movePointer(to: third)
    scenario.pointer.swipe(.moved(offset: -0.18))
    scenario.pointer.swipe(.ended(velocity: 0))
    await scenario.runUntilQuiet()
    await scenario.movePointer(to: CGPoint(x: third.x + 10, y: third.y))

    #expect(scenario.overview.selected.isEmpty)
    #expect(scenario.shown == [2, 5])
  }

  /// A swipe down that falls back has already switched to the selected workspace: the overview
  /// stays open on it, where the border was.
  @Test func aSwipeDownThatFallsBackStaysOnTheSelectedWorkspace() async throws {
    let scenario = await shownScenario(config: Self.swiping)
    await scenario.movePointer(to: try middle(of: 2, in: scenario))

    await scenario.swipe(.downward, travel: -0.05)

    #expect(scenario.overview.isShown)
    #expect(scenario.shown == [2, 5])
  }

  /// Without focus follows mouse and the gap cursor, which watch them too.
  @Test func thePointersMovesAreWatchedOnlyWhileItIsShown() async {
    var config = Config()
    config.mouse.focusFollows = false
    config.mouse.gapResize = false
    let scenario = await Scenario.overview(config: config)
    #expect(!scenario.pointer.watchesMoves)

    await scenario.command("overview show")
    #expect(scenario.pointer.watchesMoves)

    await scenario.command("overview hide")
    #expect(!scenario.pointer.watchesMoves)
  }

  /// On the vertical axis, six workspaces in a column showing three: after a switch to the fifth,
  /// the column is moved up to show it, and the pointer selects the card drawn under it.
  @Test func inAColumnThatScrollsThePointerSelectsTheCardDrawnThere() async throws {
    var config = Config()
    config.workspaces.axis = .vertical
    config.workspaces.count = 6
    config.overview.columnLength = 3
    let scenario = await shownScenario(config: config)
    await scenario.command("workspace focus 5")

    let scene = try #require(scenario.overview.refreshed.last)
    let row = try #require(scene.rows.first { $0.cards.contains { $0.number == 5 } })
    let five = try #require(row.cards.first { $0.number == 5 }).frame
    // The pointer rests mid-display, where card 5 is drawn now: it moves away clearly first.
    await scenario.movePointer(to: row.display.frame.origin)
    await scenario.movePointer(to: CGPoint(x: five.midX, y: five.midY - row.scroll(at: nil)))
    await scenario.command("overview hide")

    #expect(row.scroll(at: nil) > 0)
    #expect(scenario.overview.selected == [5])
    #expect(scenario.overview.hidden == [5])
  }
}
