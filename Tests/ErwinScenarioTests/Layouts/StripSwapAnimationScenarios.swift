import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// `window swap` in the strip animates as in every other layout: window 1 in a column of its own,
/// 2 and 3 sharing the next one; 1 and 2 trade places.
@Suite("Strip layout: a swap animates like a retile")
@MainActor
struct StripSwapAnimationScenarios {
  private func swappingFirstTwo(swap milliseconds: Int = 250) async -> Scenario {
    var config = Config()
    config.animations.swap = milliseconds
    let scenario = await Scenario(
      workspaces: [1: [1, 2, 3]], layout: .strip, config: config, animates: true)
    await scenario.focus(2)
    await scenario.command("window shrink")
    await scenario.focus(1)
    scenario.harness.windowSystem.clearRecordedCalls()
    await scenario.command("window swap next")
    return scenario
  }

  private func steps(of window: UInt32, in scenario: Scenario) -> [CGRect] {
    scenario.harness.windowSystem.frameSteps.filter { $0.id == WindowID(window) }.map(\.frame)
  }

  @Test func theWindowsChangeSizeOnTheirWay() async throws {
    let scenario = await swappingFirstTwo()
    let left = try #require(scenario.frame(of: 2))
    let top = try #require(scenario.frame(of: 1))
    #expect(left.minX < top.minX && top.maxY == scenario.frame(of: 3)?.minY, "2 | 1 over 3")

    #expect(
      steps(of: 1, in: scenario).contains { top.height < $0.height && $0.height < left.height })
    #expect(
      steps(of: 2, in: scenario).contains { top.height < $0.height && $0.height < left.height })
    #expect(steps(of: 3, in: scenario).isEmpty, "its slot stays")
  }

  @Test func aZeroSwapDurationMakesThemJump() async {
    let scenario = await swappingFirstTwo(swap: 0)
    #expect(steps(of: 1, in: scenario).isEmpty)
    #expect(steps(of: 2, in: scenario).isEmpty)
    #expect(scenario.harness.windowSystem.nudges.isEmpty)
  }
}
