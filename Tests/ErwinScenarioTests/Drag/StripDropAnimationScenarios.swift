import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// A drop in the strip slides the windows into their slots over `animations.drop` (48 ms here),
/// as in the other layouts, unless it moves a window out of view, which would slide across the
/// display: then they jump, as on a retile. Windows 1, 2 and 3 are half columns, 3 out of view.
@Suite("Strip: animated drop")
@MainActor
struct StripDropAnimationScenarios {
  private static func scenario(
    displays: [DisplayInfo] = [FakeDisplays.main], workspaces: [Int: [UInt32]] = [1: [1, 2, 3]]
  ) async -> Scenario {
    var config = Config()
    config.animations.dragPreview = 0
    config.animations.drop = 48
    return await Scenario(
      displays: displays, workspaces: workspaces, layout: .strip, config: config, animates: true,
      frameInterval: .milliseconds(16))
  }

  private func slid(_ id: UInt32, in scenario: Scenario) -> Bool {
    scenario.windowSystem.nudges.contains { $0.id == WindowID(id) }
      || scenario.windowSystem.frameSteps.contains { $0.id == WindowID(id) }
  }

  /// The user picks window 1 up, carries it to `location` and lets go there.
  private func drop(_ scenario: Scenario, at location: CGPoint) async throws {
    let slot = try #require(scenario.frame(of: 1))
    await scenario.pickUp(1, to: slot.offsetBy(dx: 40, dy: 200))
    await scenario.dragPointer(to: location)
    scenario.windowSystem.clearRecordedCalls()
    scenario.pointer.release(at: location)
    await scenario.runUntilQuiet()
  }

  @Test func droppedOnTheOtherColumnInViewTheWindowSlidesIntoIt() async throws {
    let scenario = await Self.scenario()
    let second = try #require(scenario.frame(of: 2))
    try await drop(scenario, at: CGPoint(x: second.midX, y: second.midY))
    #expect(scenario.list(1) == [2, 1, 3])
    #expect(slid(1, in: scenario))
    #expect(scenario.frame(of: 1) == second)
    #expect(scenario.isParked(3) && !slid(3, in: scenario))
  }

  @Test func droppedOutsideTheTiledAreaTheWindowSlidesBack() async throws {
    let scenario = await Self.scenario()
    let slot = try #require(scenario.frame(of: 1))
    try await drop(scenario, at: CGPoint(x: 10, y: 10))
    #expect(slid(1, in: scenario))
    #expect(scenario.frame(of: 1) == slot)
  }

  /// Window 1 arrives on the external display's strip, whose windows 3 and 4 fill the view: one
  /// of them leaves it.
  @Test func anArrivalThatMovesAWindowOutOfViewIsAtOnce() async throws {
    let scenario = await Self.scenario(
      displays: [FakeDisplays.main, FakeDisplays.secondary], workspaces: [1: [1, 2], 5: [3, 4]])
    let external = FakeDisplays.secondary.visibleFrame
    try await drop(scenario, at: CGPoint(x: external.midX - 100, y: external.midY))
    #expect(scenario.list(5).contains(1))
    #expect(scenario.isParked(3) || scenario.isParked(4))
    #expect(scenario.windowSystem.nudges.isEmpty && scenario.windowSystem.frameSteps.isEmpty)
  }
}
