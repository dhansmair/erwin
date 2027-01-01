import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

/// `layouts.pages` in the config: how many windows a page takes, changed while erwin runs.
@Suite("Pages layout: the limits of a page")
@MainActor
struct PageLimitsScenarios {
  private static func config(rows: Int, maxColumns: Int) -> Config {
    var config = Config()
    config.layouts.pages = Config.Layouts.Pages(rows: rows, maxColumns: maxColumns)
    return config
  }

  private static let thirds = [
    Region(across: 0...(1 / 3), down: 0...1), Region(across: (1 / 3)...(2 / 3), down: 0...1),
    Region(across: (2 / 3)...1, down: 0...1),
  ]

  /// To a point: an area that doesn't split evenly gives some columns one more.
  private func fills(_ window: UInt32, _ region: Region, in scenario: Scenario) -> Bool {
    guard let frame = scenario.frame(of: window) else { return false }
    let expected = scenario.rect(region)
    return abs(frame.minX - expected.minX) <= 1 && abs(frame.maxX - expected.maxX) <= 1
      && frame.height == expected.height
  }

  @Test func aPageTakesAsManyWindowsAsTheConfigAllows() async {
    let scenario = await Scenario(
      workspaces: [1: [1, 2, 3]], layout: .pages, config: Self.config(rows: 1, maxColumns: 3))
    for (id, third) in zip(UInt32(1)..., Self.thirds) {
      #expect(fills(id, third, in: scenario))
    }
  }

  @Test func fewerColumnsTakeEffectAtOnce() async {
    let scenario = await Scenario(
      workspaces: [1: [1, 2, 3]], layout: .pages, config: Self.config(rows: 1, maxColumns: 3))
    await scenario.command("config set layouts.pages.max-columns 2")
    let columns = Set([1, 2, 3].compactMap { scenario.frame(of: $0)?.minX })
    #expect(columns.count == 2)
    #expect(scenario.list(1) == [1, 2, 3])
  }

  @Test func aLowerMinimumLetsAPageBecomeOneStackAndAHigherOneOpensIt() async {
    let scenario = await Scenario(workspaces: [1: [1, 2]], layout: .pages)
    await scenario.command("config set layouts.pages.min-columns 1")
    await scenario.focus(1)
    await scenario.command("window shrink")
    await scenario.runUntilQuiet()
    #expect(scenario.frame(of: 1) == scenario.rect(.top))
    #expect(scenario.frame(of: 2) == scenario.rect(.bottom))
    await scenario.command("config set layouts.pages.min-columns 2")
    await scenario.runUntilQuiet()
    #expect(scenario.frame(of: 1) == scenario.rect(.leftHalf))
    #expect(scenario.frame(of: 2) == scenario.rect(.rightHalf))
  }

  @Test func moreRowsLetTheNextWindowOntoAFullPage() async {
    let scenario = await Scenario(workspaces: [1: [1, 2, 3, 4]], layout: .pages)
    await scenario.command("config set layouts.pages.rows 3")
    await scenario.focus(4)
    await scenario.open(makeWindow(id: 5))
    #expect([1, 2, 3, 4, 5].allSatisfy { !scenario.isParked($0) })
  }

  @Test func aWorkspaceAddedLaterHasTheLimitsToo() async {
    var config = Self.config(rows: 1, maxColumns: 3)
    config.layouts.initial = .pages
    let scenario = await Scenario(workspaces: [1: [1]], config: config)
    await scenario.command("config set workspaces.count 5")
    await scenario.command("workspace focus 5")
    for id: UInt32 in 11...13 {
      await scenario.open(makeWindow(id: id))
      await scenario.focus(id)
    }
    #expect(fills(13, Self.thirds[2], in: scenario))
  }

  @Test func aNewWorkspaceThatTakesOverWindowsFillsItsPagesUnderTheLimits() async {
    var config = Self.config(rows: 1, maxColumns: 3)
    config.layouts.initial = .pages
    let scenario = await Scenario(workspaces: [4: [1, 2, 3]], config: config)
    await scenario.command("config set displays.1.workspaces [9]")
    for (id, third) in zip(UInt32(1)..., Self.thirds) {
      #expect(fills(id, third, in: scenario))
    }
  }

  @Test func aRestartTakesTheLimitsOfTheConfigItFinds() async {
    let scenario = await Scenario(
      workspaces: [1: [1, 2, 3]], layout: .pages, config: Self.config(rows: 1, maxColumns: 3))
    let next = await scenario.restart()
    await next.command("workspace retile")
    #expect(Set([1, 2, 3].compactMap { next.frame(of: $0)?.minX }).count == 2)
  }
}
