import CoreGraphics
import ErwinCore
import ErwinTestSupport
import Testing

/// A strip of three half windows on a display with another display to its right, which it parks
/// on the left of. Window 3 comes in through the edge beside the other display.
@Suite("Strip layout: an edge with a neighbouring display")
@MainActor
struct StripNeighbourEdgeScenarios {
  private static let display = DisplayArrangement.sided([FakeDisplays.main, FakeDisplays.right])[0]

  private func strip() async -> Scenario {
    let scenario = await Scenario(
      displays: [FakeDisplays.main, FakeDisplays.right], workspaces: [1: [1, 2, 3]],
      layout: .strip, animates: true)
    await scenario.focus(1)
    scenario.windowSystem.clearRecordedCalls()
    return scenario
  }

  /// Every frame erwind asked for, step by step and at the end; a step that only moved a window
  /// has the size the window has.
  private func written(in scenario: Scenario) -> [Placement] {
    let system = scenario.windowSystem
    let nudged = system.nudges.map { nudge in
      Placement(
        id: nudge.id,
        frame: CGRect(
          origin: nudge.origin, size: scenario.frame(of: nudge.id.rawValue)?.size ?? .zero))
    }
    return system.frameSteps + system.moves + nudged
  }

  private func reachesTooFar(_ frame: CGRect) -> Bool {
    frame.maxX - Self.display.visibleFrame.maxX > NeighbourEdge.reach(width: frame.width)
  }

  @Test func aScrollNeverTakesAWindowMoreThanAQuarterOntoTheOtherDisplay() async {
    let scenario = await strip()
    await scenario.focus(3)
    #expect(scenario.frame(of: 3) == scenario.rect(.rightHalf))
    #expect(!written(in: scenario).isEmpty)
    #expect(!written(in: scenario).contains { reachesTooFar($0.frame) })
  }

  @Test func theWindowComingInWaitsParkedBeforeItAppearsAtTheEdge() async throws {
    let scenario = await strip()
    await scenario.focus(3)
    let size = try #require(scenario.frame(of: 3)).size
    let steps = scenario.windowSystem.nudges.filter { $0.id == WindowID(3) }
      .map { CGRect(origin: $0.origin, size: size) }
    let shown = steps.drop { $0.maxX <= Self.display.visibleFrame.minX + 1 }
    #expect(shown.count < steps.count, "it waits parked on the left first")
    let entry = NeighbourEdge.reach(width: scenario.rect(.rightHalf).width)
    let past = try #require(shown.first).maxX - Self.display.visibleFrame.maxX
    #expect(past > 0 && past <= entry, "then appears at most a quarter past the right edge")
  }

  @Test func aSwipeNeverTakesAWindowMoreThanAQuarterOntoTheOtherDisplay() async {
    let scenario = await strip()
    for offset in stride(from: -0.01, through: -0.15, by: -0.01) {
      scenario.pointer.swipe(offset == -0.01 ? .began : .moved(offset: offset))
      await scenario.harness.settle()
    }
    #expect(!written(in: scenario).isEmpty)
    #expect(!written(in: scenario).contains { reachesTooFar($0.frame) })
    scenario.pointer.swipe(.ended(velocity: 0))
    await scenario.harness.settle()
  }
}
