import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// `window move-to-workspace --follow` to a workspace that isn't shown on another display: that
/// display slides to it, and the window is carried there over the page, crossing the border in
/// one jump, while the display it left closes the gap. The laptop (`main`) shows workspace 1 with
/// windows 1, 2 and 3 in tall; the external display above it (`secondary`) shows workspace 5 with
/// window 11, and workspace 6 with window 12 waits parked. Window 2 goes to workspace 6.
@Suite("Several displays: following a window to a workspace not shown there carries it")
@MainActor
struct CarryToParkedWorkspaceAnimationScenarios {
  private func scenario(beside: Bool = false, retile: Int = 250) async -> Scenario {
    var config = Config()
    config.animations.retile = retile
    let scenario = await Scenario(
      displays: [FakeDisplays.main, beside ? FakeDisplays.right : FakeDisplays.secondary],
      workspaces: [1: [1, 2, 3], 5: [11], 6: [12]], config: config, animates: true)
    await scenario.focus(2)
    scenario.windowSystem.clearRecordedCalls()
    return scenario
  }

  private func steps(of window: UInt32, in scenario: Scenario) -> [CGRect] {
    scenario.windowSystem.frameSteps.filter { $0.id == WindowID(window) }.map(\.frame)
  }

  @Test func theWindowIsCarriedOverTheSlideAndTheLaptopClosesTheGap() async {
    let scenario = await scenario()
    await scenario.command("window move-to-workspace 6 --follow")

    let travel = steps(of: 2, in: scenario)
    #expect(travel.contains { $0.minY >= 0 }, "it moves on the laptop")
    #expect(travel.contains { $0.maxY <= 0 }, "and on the external display")
    #expect(!travel.contains { $0.minY < 0 && $0.maxY > 0 }, "it never straddles the border")
    #expect(!steps(of: 3, in: scenario).isEmpty, "the laptop closes the gap as it goes")
    #expect(scenario.frame(of: 3) == scenario.rect(.rightHalf))
    #expect(scenario.isParked(11))
    #expect(!scenario.isParked(2) && !scenario.isParked(12))
    #expect(FakeDisplays.secondary.visibleFrame.contains(scenario.frame(of: 2) ?? .zero))
    #expect(scenario.list(6).contains(2))
  }

  @Test func aFloatedWindowIsCarriedToWhereItFloatsThere() async {
    let scenario = await scenario()
    await scenario.command("window float on")
    let floated = scenario.frame(of: 2)
    scenario.windowSystem.clearRecordedCalls()
    await scenario.command("window move-to-workspace 6 --follow")

    let travel = steps(of: 2, in: scenario)
    #expect(travel.contains { $0.minY >= 0 }, "it moves on the laptop")
    #expect(travel.contains { $0.maxY <= 0 }, "and on the external display")
    #expect(!travel.contains { $0.minY < 0 && $0.maxY > 0 }, "it never straddles the border")
    #expect(
      scenario.frame(of: 2)
        == floated.map {
          DisplayGeometry.frame($0, carriedFrom: FakeDisplays.main, to: FakeDisplays.secondary)
        })
    #expect(scenario.isFloated(2))
  }

  @Test func thePageMovesFirstAndTheWindowLandsLast() async {
    let scenario = await scenario()
    await scenario.start("window move-to-workspace 6 --follow")
    await scenario.wait(.milliseconds(40))
    #expect(scenario.windowSystem.nudges.contains { $0.id == WindowID(11) }, "the page is moving")
    #expect(steps(of: 2, in: scenario).isEmpty, "the window waits")
    await scenario.runUntilQuiet()
    #expect(FakeDisplays.secondary.visibleFrame.contains(scenario.frame(of: 2) ?? .zero))
  }

  @Test func besideTheOtherDisplayItStillGoesThereAtOnce() async {
    let scenario = await scenario(beside: true)
    await scenario.command("window move-to-workspace 6 --follow")

    #expect(steps(of: 2, in: scenario).isEmpty)
    #expect(steps(of: 3, in: scenario).isEmpty, "the laptop re-tiles at once, as before")
    #expect(FakeDisplays.right.visibleFrame.contains(scenario.frame(of: 2) ?? .zero))
    #expect(scenario.frame(of: 3) == scenario.rect(.rightHalf))
  }

  @Test func withRetilingAtOnceTheWindowGoesThereAtOnce() async {
    let scenario = await scenario(retile: 0)
    await scenario.command("window move-to-workspace 6 --follow")

    #expect(steps(of: 2, in: scenario).isEmpty)
    #expect(steps(of: 3, in: scenario).isEmpty)
    #expect(FakeDisplays.secondary.visibleFrame.contains(scenario.frame(of: 2) ?? .zero))
    #expect(scenario.frame(of: 3) == scenario.rect(.rightHalf))
  }
}
