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

  /// As a terminal rounds its width to whole characters: the column keeps its width.
  @Test func aWindowAFewPointsShortLeavesItsColumnAlone() async throws {
    let half = Region.leftHalf.rect(in: Self.display.visibleFrame).width
    let scenario = await strip(fixedWidth: half - 8)
    #expect(scenario.frame(of: 2) == scenario.rect(.rightHalf))
  }
}
