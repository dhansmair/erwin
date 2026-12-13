import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// On the vertical axis a sideways swipe in the overview scrolls the view of the card with the
/// border, as the same swipe does outside it. Workspaces 1 (windows 1, 2, 3) and 2 (4, 5, 6) are
/// strips of half windows, workspace 1 on screen with windows 1 and 2 in view. With the default
/// `swipe-distance` of 0.3, a swipe of 0.1 trackpad widths moves the view a third of the display,
/// past half a column.
@Suite("Overview: scrolling a strip card")
@MainActor
struct OverviewViewSwipeScenarios {
  private func shownScenario(layout: LayoutKind = .strip) async -> Scenario {
    var config = Config()
    config.workspaces.axis = .vertical
    let scenario = await Scenario(
      workspaces: [1: [1, 2, 3], 2: [4, 5, 6]], layout: layout, config: config)
    await scenario.focus(1)
    await scenario.command("overview show")
    return scenario
  }

  private func swipe(_ updates: SwipeUpdate..., in scenario: Scenario) async {
    for update in updates { scenario.pointer.swipe(update) }
    await scenario.harness.settle()
  }

  @Test func aSidewaysSwipeScrollsTheCurrentStripBehindTheOverview() async throws {
    let scenario = await shownScenario()

    await swipe(.began, .moved(offset: -0.1), .ended(velocity: 0), in: scenario)

    #expect(scenario.overview.isShown)
    #expect(scenario.isParked(1))
    #expect(scenario.frame(of: 2) == scenario.rect(.leftHalf))
    #expect(scenario.frame(of: 3) == scenario.rect(.rightHalf))
    let settled = try #require(scenario.overview.scrolledCards.last)
    #expect(settled.number == 1)
    #expect(settled.isSettling)
    #expect(settled.offset > 0)
    #expect(scenario.shown == [1])
  }

  @Test func theCardFollowsTheFingersBeforeAnythingIsDecided() async throws {
    let scenario = await shownScenario()

    await swipe(.began, .moved(offset: -0.05), in: scenario)

    let following = try #require(scenario.overview.scrolledCards.last)
    #expect(following.number == 1)
    #expect(!following.isSettling)
    #expect(following.offset > 0)
    #expect(scenario.frame(of: 1) == scenario.rect(.leftHalf), "the windows wait for the release")
  }

  @Test func aShortSwipeGlidesBackAndLeavesTheView() async throws {
    let scenario = await shownScenario()

    await swipe(.began, .moved(offset: -0.02), .ended(velocity: 0), in: scenario)

    let settled = try #require(scenario.overview.scrolledCards.last)
    #expect(settled.isSettling)
    #expect(settled.offset == 0)
    #expect(scenario.frame(of: 1) == scenario.rect(.leftHalf))
  }

  @Test func theSwipeScrollsTheSelectedCardNotTheCurrentOne() async throws {
    let scenario = await shownScenario()
    let scene = try #require(scenario.overview.shown.last)
    let card = try #require(scene.rows.flatMap(\.cards).first { $0.number == 2 })
    // The pointer rests at the display's middle, card 2's too: away from it is a clear move.
    await scenario.movePointer(to: CGPoint(x: card.frame.minX + 20, y: card.frame.midY))
    #expect(scenario.overview.selected == [2])

    await swipe(.began, .moved(offset: -0.1), .ended(velocity: 0), in: scenario)

    #expect(scenario.overview.scrolledCards.last?.number == 2)
    #expect(scenario.overview.selected == [2], "the selection stays")
    #expect(scenario.frame(of: 1) == scenario.rect(.leftHalf), "workspace 1 keeps its view")
    await scenario.command("overview hide")
    #expect(scenario.shown == [2])
    #expect(scenario.isParked(4))
    #expect(scenario.frame(of: 5) == scenario.rect(.leftHalf))
  }

  @Test func onACardWithoutAViewASidewaysSwipeDoesNothing() async {
    let scenario = await shownScenario(layout: .tall)

    await swipe(.began, .moved(offset: -0.1), .ended(velocity: 0), in: scenario)

    #expect(scenario.overview.isShown)
    #expect(scenario.overview.scrolledCards.isEmpty)
    #expect(scenario.overview.highlighted.isEmpty)
  }
}
