import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

/// Dragging on a full page, with gaps of 10 within and around it: windows 1 and 2 stacked beside 3
/// and 4, and window 5 out of view on the next page.
@Suite("Resizing in pages")
@MainActor
struct PagesResizeScenarios {
  private static let config: Config = {
    var config = Config()
    config.gaps.inner = 10
    config.gaps.outer = 10
    config.mouse.gapResize = true
    return config
  }()

  private static func scenario() async -> Scenario {
    await Scenario(workspaces: [1: [1, 2, 3, 4, 5]], layout: .pages, config: config)
  }

  @Test func theGapBetweenTheColumnsIsADivider() async {
    let scenario = await Self.scenario()
    let before = scenario.frame(of: 1) ?? .null
    let gap = CGPoint(x: before.maxX + 5, y: before.midY)
    #expect(await scenario.dragGap(at: gap, by: CGVector(dx: 200, dy: 0)))
    let widened = scenario.frame(of: 1) ?? .null
    #expect(abs(widened.width - (before.width + 200)) <= 1)
    #expect(scenario.frame(of: 2)?.width == widened.width)
    #expect(scenario.frame(of: 3)?.minX == widened.maxX + 10)
    #expect(scenario.isParked(5))
    let next = await scenario.restart(config: Self.config)
    #expect(next.frame(of: 1) == widened, "a restart keeps the sizes")
  }

  @Test func theGapBetweenTwoRowsIsADivider() async {
    let scenario = await Self.scenario()
    let before = scenario.frame(of: 3) ?? .null
    let gap = CGPoint(x: before.midX, y: before.maxY + 5)
    #expect(await scenario.dragGap(at: gap, by: CGVector(dx: 0, dy: -100)))
    let lower = scenario.frame(of: 3) ?? .null
    #expect(abs(lower.height - (before.height - 100)) <= 1)
    #expect(scenario.frame(of: 4)?.minY == lower.maxY + 10)
    #expect(scenario.frame(of: 1)?.height == before.height, "the other column stays")
  }

  /// Window 5 waits parked past this edge, with the outer gap between.
  @Test func thePagesOuterEdgeIsNone() async {
    let scenario = await Self.scenario()
    let edge = CGPoint(x: scenario.rect(.full).maxX - 5, y: scenario.frame(of: 3)?.midY ?? 0)
    #expect(await !scenario.dragGap(at: edge, by: CGVector(dx: -200, dy: 0)))
  }

  @Test func aWindowDroppedOnAnothersSlotGoesInThere() async {
    let scenario = await Self.scenario()
    await scenario.drag(1, to: .rightBottom)
    #expect(scenario.list(1) == [2, 3, 4, 1, 5])
    #expect(scenario.isParked(5))
  }
}
