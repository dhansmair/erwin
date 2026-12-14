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

  /// Drags window 1's left edge, an outer edge, past the display's left edge by the area's
  /// width, as the app follows the pointer: the column turns full and pushes the others out of
  /// view. The button stays down.
  private static func widenFirstToFull(in scenario: Scenario) async {
    let area = FakeDisplays.main.visibleFrame
    let before = scenario.frame(of: 1) ?? .null
    scenario.pointer.isPrimaryButtonDown = true
    await scenario.windowSystem.userMoves(
      1,
      to: CGRect(
        x: before.minX - area.width, y: before.minY, width: before.width + area.width,
        height: before.height))
  }

  @Test func draggingTheGapBetweenTwoColumnsNarrowsTheSecond() async {
    let scenario = await Self.scenario()
    let area = FakeDisplays.main.visibleFrame
    let before = scenario.frame(of: 1) ?? .null
    #expect(await scenario.dragGap(at: Self.gap(after: 1, in: scenario), by: .init(dx: 200, dy: 0)))
    let widened = scenario.frame(of: 1) ?? .null
    #expect(abs(widened.width - (before.width + 200)) <= 1)
    #expect(scenario.frame(of: 2)?.minX == widened.maxX + 10)
    #expect(scenario.frame(of: 2)?.maxX == area.maxX, "the second gives up the width")
    #expect(scenario.isParked(3))
    await scenario.command("workspace retile")
    #expect(scenario.frame(of: 1) == widened, "the column keeps its width")
  }

  @Test func focusingTheSecondColumnAfterADividerDragKeepsTheFirstInView() async {
    let scenario = await Self.scenario()
    let area = FakeDisplays.main.visibleFrame
    #expect(await scenario.dragGap(at: Self.gap(after: 1, in: scenario), by: .init(dx: 80, dy: 0)))
    await scenario.focus(2)
    #expect(scenario.frame(of: 1)?.minX == area.minX)
    #expect(scenario.frame(of: 2)?.maxX == area.maxX)
  }

  @Test func aModifierResizeTradesWidthWithTheNextColumn() async {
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
    #expect(scenario.frame(of: 2)?.maxX == FakeDisplays.main.visibleFrame.maxX)
    #expect(scenario.isParked(3), "3 stays out of view")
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
    await Self.widenFirstToFull(in: scenario)
    #expect(scenario.isParked(2), "window 2 is pushed past the right edge")
  }

  /// Past an edge with a neighbouring display, a column parks rather than reach onto it; the one
  /// being resized stays under the pointer until the resize ends. The modifier takes the edge
  /// toward the column in view instead, which trades width and never reaches past.
  @Test(
    .disabled("the modifier can't take the outer edge yet"),
    .bug("https://github.com/dhansmair/erwin/issues/303"))
  func theWindowBeingResizedStaysWhileItReachesPastTheEdge() async {
    let scenario = await Self.scenario(displays: [FakeDisplays.main, FakeDisplays.right])
    let before = scenario.frame(of: 2) ?? .null
    let start = CGPoint(x: before.maxX - 50, y: before.midY)
    scenario.pointer.beginGrab(.resize, at: start)
    scenario.pointer.moveGrab(to: CGPoint(x: start.x + 300, y: start.y))
    await scenario.harness.settle()
    #expect(scenario.frame(of: 2)?.minX == before.minX, "not parked")
    #expect(abs((scenario.frame(of: 2)?.width ?? 0) - (before.width + 300)) <= 1)
  }

  @Test func theViewFitsTheFocusedWindowOnceTheDragEnds() async {
    let scenario = await Self.scenario()
    await scenario.focus(2)
    let area = FakeDisplays.main.visibleFrame
    await Self.widenFirstToFull(in: scenario)
    await scenario.release(at: CGPoint(x: area.minX, y: area.midY))
    #expect(scenario.frame(of: 2)?.maxX == area.maxX, "just far enough to show it whole")
    #expect((scenario.frame(of: 1)?.minX ?? 0) < area.minX, "the full window is cut")
    #expect(scenario.isParked(3))
  }

  @Test func theViewFitsTheFocusedWindowWhenACommandEndsTheDrag() async {
    let scenario = await Self.scenario()
    await scenario.focus(2)
    let area = FakeDisplays.main.visibleFrame
    await Self.widenFirstToFull(in: scenario)
    await scenario.command("workspace focus 2")
    await scenario.command("workspace focus 1")
    #expect(scenario.frame(of: 2)?.maxX == area.maxX)
    #expect((scenario.frame(of: 1)?.minX ?? 0) < area.minX, "the full window is cut")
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
