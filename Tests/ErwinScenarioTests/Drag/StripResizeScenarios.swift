import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// Resizing on a strip workspace: windows 1, 2 and 3 as half columns with a gap of 10, 1 and 2
/// in view and 3 parked.
@Suite("Resizing in the strip")
@MainActor
struct StripResizeScenarios {
  private static func scenario(
    _ ids: [UInt32] = [1, 2, 3], displays: [DisplayInfo] = [FakeDisplays.main]
  ) async -> Scenario {
    var config = Config()
    config.gaps.inner = 10
    config.mouse.gapResize = true
    let scenario = await Scenario(
      displays: displays, workspaces: [1: ids, 2: [9]], layout: .strip, config: config)
    scenario.windowSystem.clearRecordedCalls()
    return scenario
  }

  /// The middle of the gap after window `id`, halfway down.
  private static func gap(after id: UInt32, in scenario: Scenario) -> CGPoint {
    let frame = scenario.frame(of: id) ?? .null
    return CGPoint(x: frame.maxX + 5, y: frame.midY)
  }

  @Test func draggingTheGapBetweenTwoColumnsWidensTheFirst() async {
    let scenario = await Self.scenario()
    let before = scenario.frame(of: 1) ?? .null
    #expect(await scenario.dragGap(at: Self.gap(after: 1, in: scenario), by: .init(dx: 200, dy: 0)))
    let widened = scenario.frame(of: 1) ?? .null
    #expect(abs(widened.width - (before.width + 200)) <= 1)
    #expect(scenario.frame(of: 2)?.minX == widened.maxX + 10)
    #expect(scenario.isParked(3))
    await scenario.command("workspace retile")
    #expect(scenario.frame(of: 1) == widened, "the column keeps its width")
  }

  @Test func aModifierResizeNarrowsTheColumnAndTheNextFollow() async {
    let scenario = await Self.scenario()
    let before = scenario.frame(of: 1) ?? .null
    let start = CGPoint(x: before.maxX - 50, y: before.midY)
    scenario.pointer.beginGrab(.resize, at: start)
    scenario.pointer.moveGrab(to: CGPoint(x: start.x - 300, y: start.y))
    await scenario.harness.settle()
    let end = CGPoint(x: start.x - 300, y: start.y)
    scenario.pointer.endGrab(at: end)
    await scenario.harness.settle()
    let narrowed = scenario.frame(of: 1) ?? .null
    #expect(abs(narrowed.width - (before.width - 300)) <= 1)
    #expect(scenario.frame(of: 2)?.minX == narrowed.maxX + 10)
    #expect(
      scenario.frame(of: 3)?.minX == (scenario.frame(of: 2)?.maxX ?? 0) + 10, "3 comes into view")
  }

  @Test func anEdgeDragKeepsItsWidthAfterTheRelease() async {
    let scenario = await Self.scenario()
    let before = scenario.frame(of: 2) ?? .null
    scenario.pointer.isPrimaryButtonDown = true
    let narrower = CGRect(x: before.minX, y: before.minY, width: 500, height: before.height)
    await scenario.windowSystem.userMoves(2, to: narrower)
    await scenario.release(at: CGPoint(x: narrower.maxX, y: narrower.midY))
    #expect(abs((scenario.frame(of: 2)?.width ?? 0) - 500) <= 1)
    #expect(scenario.frame(of: 1)?.minX == FakeDisplays.main.visibleFrame.minX)
  }

  @Test func aColumnPushedOutOfViewParksWhileTheDragGoesOn() async {
    let scenario = await Self.scenario()
    let area = FakeDisplays.main.visibleFrame
    scenario.pointer.isPrimaryButtonDown = true
    await scenario.windowSystem.userMoves(1, to: area)
    #expect(scenario.isParked(2), "window 2 is pushed past the right edge")
  }

  /// Past an edge with a neighbouring display, a column parks rather than reach onto it; the one
  /// being resized stays under the pointer until the resize ends.
  @Test func theWindowBeingResizedStaysWhileItReachesPastTheEdge() async {
    let scenario = await Self.scenario(displays: [FakeDisplays.main, FakeDisplays.right])
    let before = scenario.frame(of: 2) ?? .null
    let start = CGPoint(x: before.minX + 50, y: before.midY)
    scenario.pointer.beginGrab(.resize, at: start)
    scenario.pointer.moveGrab(to: CGPoint(x: start.x - 300, y: start.y))
    await scenario.harness.settle()
    #expect(scenario.frame(of: 2)?.minX == before.minX, "not parked")
    #expect(abs((scenario.frame(of: 2)?.width ?? 0) - (before.width + 300)) <= 1)
  }

  @Test func theViewFitsTheFocusedWindowOnceTheDragEnds() async {
    let scenario = await Self.scenario()
    await scenario.focus(2)
    let area = FakeDisplays.main.visibleFrame
    #expect(
      await scenario.dragGap(at: Self.gap(after: 1, in: scenario), by: .init(dx: area.width, dy: 0))
    )
    #expect(scenario.isParked(1), "the view moved on to the focused window")
    #expect(scenario.frame(of: 2)?.minX == area.minX)
  }

  @Test func theViewFitsTheFocusedWindowWhenACommandEndsTheDrag() async {
    let scenario = await Self.scenario()
    await scenario.focus(2)
    let area = FakeDisplays.main.visibleFrame
    let gap = Self.gap(after: 1, in: scenario)
    await scenario.movePointer(to: gap)
    #expect(scenario.pointer.beginGrab(.gap, at: gap))
    scenario.pointer.moveGrab(to: CGPoint(x: gap.x + area.width, y: gap.y))
    await scenario.runUntilQuiet()
    await scenario.command("workspace focus 2")
    await scenario.command("workspace focus 1")
    #expect(scenario.isParked(1), "out of view, it waits parked")
    #expect(scenario.frame(of: 2)?.minX == area.minX)
  }

  @Test func draggingTheGapBetweenTwoWindowsOfAColumnMovesTheirDivider() async {
    let scenario = await Self.scenario()
    await scenario.focus(1)
    await scenario.command("window shrink")
    let upper = scenario.frame(of: 1) ?? .null
    let gap = CGPoint(x: upper.midX, y: upper.maxY + 5)
    #expect(await scenario.dragGap(at: gap, by: .init(dx: 0, dy: -200)))
    let resized = scenario.frame(of: 1) ?? .null
    #expect(abs(resized.maxY - (upper.maxY - 200)) <= 1)
    #expect(scenario.frame(of: 2)?.minY == resized.maxY + 10)
    #expect(scenario.frame(of: 2)?.minX == upper.minX, "both stay in their column")
  }
}
