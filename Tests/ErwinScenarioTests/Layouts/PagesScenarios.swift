import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// The pages layout on the primary display, as opening, closing and looking at pages show it.
@Suite("Pages layout: windows on pages")
@MainActor
struct PagesScenarios {
  /// Windows 1 to `count`, opened one after the other on workspace 1.
  private func pages(
    _ count: UInt32, displays: [DisplayInfo] = [FakeDisplays.main]
  ) async -> Scenario {
    let scenario = await Scenario(displays: displays, workspaces: [1: [1]], layout: .pages)
    for id in 2...count {
      await scenario.open(makeWindow(id: id))
      await scenario.focus(id)
    }
    return scenario
  }

  private func expectFullFirstPage(_ scenario: Scenario) {
    #expect(scenario.frame(of: 1) == scenario.rect(.leftTop))
    #expect(scenario.frame(of: 2) == scenario.rect(.leftBottom))
    #expect(scenario.frame(of: 3) == scenario.rect(.rightTop))
    #expect(scenario.frame(of: 4) == scenario.rect(.rightBottom))
  }

  @Test func fourWindowsFillAPageAndTheFifthOpensOnTheNext() async {
    let scenario = await pages(4)
    expectFullFirstPage(scenario)
    await scenario.open(makeWindow(id: 5))
    await scenario.focus(5)
    #expect(scenario.frame(of: 5) == scenario.rect(.full))
    #expect([1, 2, 3, 4].allSatisfy(scenario.isParked))
  }

  @Test func closingTheWindowThatMovedOthersPutsThemBack() async {
    let scenario = await pages(4)
    await scenario.close(4)
    #expect(scenario.frame(of: 1) == scenario.rect(.leftHalf))
    #expect(scenario.frame(of: 2) == scenario.rect(.rightTop))
    #expect(scenario.frame(of: 3) == scenario.rect(.rightBottom))
  }

  @Test func closingTheLastWindowOfAPageKeepsThePageWhileOthersAreOnIt() async {
    let scenario = await pages(5)
    await scenario.focus(4)
    await scenario.close(4)
    #expect(scenario.focused == 3)
    #expect(!scenario.isParked(3))
    #expect(scenario.isParked(5))
  }

  @Test func closingAPagesOnlyWindowGoesBackToTheWindowUsedOnTheOneBefore() async {
    let scenario = await pages(5)
    await scenario.focus(2)
    await scenario.focus(5)
    await scenario.close(5)
    #expect(scenario.focused == 2)
  }

  /// macOS 27 reports the app's pick before the close.
  @Test(arguments: [UInt32(2), 3])
  func theAppsPickOnThePageBeforeLeavesTheWindowLastUsedThere(pick: UInt32) async {
    let scenario = await pages(5)
    await scenario.focus(1)
    await scenario.focus(2)
    await scenario.focus(5)
    await scenario.focusThenClose(5, next: pick)
    #expect(scenario.harness.manager.rows.focused.current.lastFocused == WindowID(2))
    #expect(!scenario.isParked(2))
  }

  /// The page turns to the app's pick before the close is known, and moving the closed window fails.
  @Test func theAppsPickOnAnotherPageIsTakenBack() async {
    let scenario = await pages(5)
    await scenario.focus(4)
    scenario.windowSystem.windows.removeAll { $0.id == WindowID(4) }
    await scenario.focusThenClose(4, next: 5)
    #expect(scenario.focused == 3)
    #expect(!scenario.isParked(3))
    #expect(scenario.isParked(5))
  }

  @Test func theFocusTurnsToThePageOfItsWindow() async {
    let scenario = await pages(5)
    await scenario.command("window focus prev")
    #expect(scenario.focused == 4)
    expectFullFirstPage(scenario)
    #expect(scenario.isParked(5))
  }

  @Test func aSwipeTurnsAPageAndStopsAtTheLast() async {
    let scenario = await pages(5)
    await scenario.swipe(.right)
    expectFullFirstPage(scenario)
    #expect(scenario.isParked(5))
    await scenario.swipe(.left)
    #expect(scenario.frame(of: 5) == scenario.rect(.full))
    await scenario.swipe(.left)
    #expect(scenario.frame(of: 5) == scenario.rect(.full))
    #expect(scenario.shown == [1], "it never leaves the workspace")
  }

  @Test func inTheOverviewASidewaysSwipeTurnsThePageOfAColumnOfWorkspaces() async {
    var config = Config()
    config.workspaces.axis = .vertical
    let scenario = await Scenario(
      workspaces: [1: [1, 2, 3, 4, 5]], layout: .pages, config: config)
    await scenario.focus(1)
    await scenario.command("overview show")
    for update in [SwipeUpdate.began, .moved(offset: -0.2), .ended(velocity: 0)] {
      scenario.pointer.swipe(update)
    }
    await scenario.harness.settle()
    #expect(scenario.overview.isShown)
    #expect(scenario.frame(of: 5) == scenario.rect(.full))
    #expect(scenario.isParked(1))
  }

  @Test func aRestartKeepsThePagesAndTheOneInView() async {
    let scenario = await pages(5)
    await scenario.focus(2)
    let next = await scenario.restart()
    #expect(next.windowSystem.moves.isEmpty, "every window is already where it belongs")
    await next.command("workspace retile")
    expectFullFirstPage(next)
    await next.close(4)
    #expect(next.frame(of: 1) == next.rect(.leftHalf), "put back as before window 4 opened")
  }

  @Test func windowsThatCloseDuringARestartLeaveTheirPage() async {
    let scenario = await pages(5)
    await scenario.focus(1)
    let next = await scenario.restart(closing: [5, 4])
    await next.command("workspace retile")
    #expect(next.frame(of: 1) == next.rect(.leftHalf))
    #expect(next.frame(of: 3) == next.rect(.rightBottom))
  }

  @Test func fromAnotherLayoutTheWindowsFillPagesInListOrder() async {
    let scenario = await Scenario(workspaces: [1: [1, 2, 3, 4, 5]], layout: .tall)
    await scenario.command("layout set pages")
    expectFullFirstPage(scenario)
    #expect(scenario.isParked(5))
    await scenario.command("layout set tall")
    #expect(scenario.list(1) == [1, 2, 3, 4, 5])
    #expect(scenario.frame(of: 1) == scenario.rect(.leftHalf))
  }

  @Test func aWindowTooWideForItsColumnStaysOnTheDisplayBesideAnother() async throws {
    let scenario = await Scenario(
      displays: [FakeDisplays.main, FakeDisplays.right], workspaces: [1: [1, 2]], layout: .pages)
    let area = scenario.rect(.full)
    scenario.windowSystem.fixedSizes[WindowID(2)] = CGSize(width: 1000, height: area.height)
    await scenario.command("workspace retile")
    await scenario.runUntilQuiet()
    let wide = try #require(scenario.frame(of: 2))
    #expect(wide.width == 1000)
    #expect(abs(wide.maxX - area.maxX) <= 1, "a limit is kept in thousandths of the view")
    #expect(scenario.frame(of: 1) == scenario.rect(.leftHalf), "nothing else moves")
  }

  @Test func growAndShrinkMoveWindowsBetweenPages() async {
    let scenario = await pages(3)
    await scenario.focus(1)
    await scenario.command("window grow")
    await scenario.runUntilQuiet()
    #expect(scenario.frame(of: 1) == scenario.rect(.full))
    #expect([2, 3].allSatisfy(scenario.isParked))
    await scenario.command("window shrink")
    await scenario.runUntilQuiet()
    #expect(scenario.frame(of: 1) == scenario.rect(.leftHalf))
    #expect(scenario.frame(of: 3) == scenario.rect(.rightBottom))
  }

  @Test func shrinkWithNothingToBringSaysSo() async {
    let scenario = await pages(2)
    #expect(
      await scenario.command("window shrink")
        == .message("there is no window after this column to pull in"))
  }
}
