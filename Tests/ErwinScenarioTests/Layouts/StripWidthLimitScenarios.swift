import CoreGraphics
import ErwinCore
import ErwinTestSupport
import Testing

/// A strip of three half columns on a display that parks on its left, another display lying to
/// its right; window 1 keeps one width whatever it is asked, as System Settings does.
@Suite("Strip layout: a window with a fixed width")
@MainActor
struct StripWidthLimitScenarios {
  private static let display = DisplayArrangement.sided([FakeDisplays.main, FakeDisplays.right])[0]

  /// Narrower and wider than the half column it sits in.
  nonisolated static let widths: [CGFloat] = [740, 1000]

  private func strip(fixedWidth width: CGFloat) async -> Scenario {
    let scenario = await Scenario(
      displays: [FakeDisplays.main, FakeDisplays.right], workspaces: [1: [1, 2, 3]],
      layout: .strip)
    let height = Self.display.visibleFrame.height
    scenario.windowSystem.fixedSizes[WindowID(1)] = CGSize(width: width, height: height)
    _ = await scenario.command("workspace retile")
    await scenario.runUntilQuiet()
    return scenario
  }

  @Test(arguments: widths)
  func theNextColumnStartsWhereTheWindowEnds(width: CGFloat) async throws {
    let scenario = await strip(fixedWidth: width)
    let first = try #require(scenario.frame(of: 1))
    let second = try #require(scenario.frame(of: 2))
    #expect(first.width == width)
    #expect(second.minX == first.maxX)
  }

  @Test(arguments: widths)
  func outOfViewOnTheLeftItShowsNoMoreThanTheSliver(width: CGFloat) async throws {
    let scenario = await strip(fixedWidth: width)
    await scenario.focus(3)
    await scenario.runUntilQuiet()
    let first = try #require(scenario.frame(of: 1))
    #expect(first.maxX <= Self.display.visibleFrame.minX + 1)
    #expect(scenario.isParked(1))
  }

  /// An app that reports its old size when asked, and the size it took a moment later: the
  /// limit taken from the first report gives way to the second.
  @Test func aLaterReportOutsideALimitDropsIt() async throws {
    let scenario = await Scenario(
      displays: [FakeDisplays.main, FakeDisplays.right], workspaces: [1: [1, 2, 3]],
      layout: .strip)
    let slot = scenario.rect(.leftHalf)
    scenario.windowSystem.offLandings[WindowID(1)] = CGRect(
      origin: slot.origin, size: CGSize(width: 500, height: slot.height))
    _ = await scenario.command("workspace retile")
    await scenario.runUntilQuiet()
    // A limit is kept in thousandths of the view, so the column may be a point wider.
    let second = try #require(scenario.frame(of: 2))
    #expect(abs(second.minX - (slot.minX + 500)) <= 1, "learned from the first report")

    var window = try #require(scenario.windowSystem.windows.first { $0.id == WindowID(1) })
    window.frame = slot
    await scenario.change(window)
    #expect(scenario.frame(of: 2) == scenario.rect(.rightHalf))
  }

  /// The window takes no more width, so grow is refused and nothing moves: the next column
  /// doesn't slide away and back.
  @Test func growOnAWindowAtItsWidestMovesNothing() async {
    let scenario = await strip(fixedWidth: 740)
    await scenario.focus(1)
    scenario.windowSystem.clearRecordedCalls()
    let reply = await scenario.command("window grow")
    await scenario.runUntilQuiet()
    #expect(reply == .message("the window is already as wide as it gets"))
    #expect(scenario.windowSystem.moves.isEmpty)
    #expect(scenario.windowSystem.nudges.isEmpty)
    #expect(scenario.windowSystem.frameSteps.isEmpty)
  }

  /// As a terminal rounds its width to whole characters: the column keeps its width.
  @Test func aWindowAFewPointsShortLeavesItsColumnAlone() async throws {
    let half = Region.leftHalf.rect(in: Self.display.visibleFrame).width
    let scenario = await strip(fixedWidth: half - 8)
    #expect(scenario.frame(of: 2) == scenario.rect(.rightHalf))
  }

  /// A swipe's steps teach no widths, so the view isn't changed under the fingers; the frames it
  /// comes to rest at do.
  @Test func aSwipeLearnsOnlyWhereItEnds() async {
    let scenario = await Scenario(workspaces: [1: [1, 2, 3]], layout: .strip)
    await scenario.focus(1)
    let height = FakeDisplays.main.visibleFrame.height
    scenario.windowSystem.fixedSizes[WindowID(2)] = CGSize(width: 600, height: height)
    scenario.pointer.swipe(.began)
    scenario.pointer.swipe(.moved(offset: -0.075))
    await scenario.harness.settle()
    #expect(scenario.tiledWindow(2) == TiledWindow(WindowID(2)))
    scenario.pointer.swipe(.ended(velocity: 0))
    await scenario.runUntilQuiet()
    #expect(scenario.tiledWindow(2).maxWidth != nil)
  }
}
