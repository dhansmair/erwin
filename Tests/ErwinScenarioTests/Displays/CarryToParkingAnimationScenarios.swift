import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// `window move-to-workspace` without `--follow` to a workspace that isn't shown on another
/// display: the window travels across, crossing the border in one jump, to its parking spot on
/// that display, while the display it left closes the gap; the other display goes on showing
/// what it shows. The laptop (`main`) shows workspace 1 with windows 1, 2 and 3 in tall; the
/// external display above it (`secondary`) shows workspace 5 with window 11, and workspace 6 with
/// window 12 waits parked. Window 2 goes to workspace 6.
@Suite("Several displays: a window sent to a workspace not shown there travels to park")
@MainActor
struct CarryToParkingAnimationScenarios {
  private func scenario(retile: Int = 250, beside: Bool = false) async -> Scenario {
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

  @Test func theWindowTravelsAcrossToItsParkingSpotThere() async {
    let scenario = await scenario()
    await scenario.command("window move-to-workspace 6")

    let travel = steps(of: 2, in: scenario)
    #expect(travel.contains { $0.minY >= 0 }, "it moves on the laptop")
    #expect(travel.contains { $0.maxY <= 0 }, "and on the external display")
    #expect(!travel.contains { $0.minY < 0 && $0.maxY > 0 }, "it never straddles the border")
    #expect(scenario.isParked(2))
    #expect(scenario.frame(of: 2).map { $0.maxY <= 0 } == true, "parked on the external display")
    #expect(scenario.list(6).contains(2))
  }

  @Test func aFloatedWindowTravelsToItsParkingSpotThere() async {
    let scenario = await scenario()
    await scenario.command("window float on")
    scenario.windowSystem.clearRecordedCalls()
    await scenario.command("window move-to-workspace 6")

    let travel = steps(of: 2, in: scenario)
    #expect(travel.contains { $0.minY >= 0 }, "it moves on the laptop")
    #expect(travel.contains { $0.maxY <= 0 }, "and on the external display")
    #expect(scenario.isParked(2))
    #expect(scenario.frame(of: 2).map { $0.maxY <= 0 } == true, "parked on the external display")
    #expect(scenario.isFloated(2))
  }

  @Test func theLaptopClosesTheGapAndTheExternalDisplayStaysAsItIs() async {
    let scenario = await scenario()
    await scenario.command("window move-to-workspace 6")

    #expect(!steps(of: 3, in: scenario).isEmpty, "the laptop closes the gap as it goes")
    #expect(scenario.frame(of: 3) == scenario.rect(.rightHalf))
    #expect(steps(of: 11, in: scenario).isEmpty)
    #expect(scenario.windowSystem.nudges.allSatisfy { $0.id != WindowID(11) })
    #expect(!scenario.isParked(11) && scenario.isParked(12))
    #expect(scenario.focusedDisplay == 1)
  }

  @Test func withRetilingAtOnceItParksThereAtOnce() async {
    let scenario = await scenario(retile: 0)
    await scenario.command("window move-to-workspace 6")

    #expect(steps(of: 2, in: scenario).isEmpty)
    #expect(scenario.isParked(2))
    #expect(scenario.frame(of: 3) == scenario.rect(.rightHalf))
  }

  @Test func toAWorkspaceThatScrollsItParksThereAtOnce() async {
    let scenario = await scenario()
    await scenario.command("workspace focus 6")
    await scenario.command("layout set strip")
    await scenario.command("workspace focus 5")
    await scenario.focus(2)
    scenario.windowSystem.clearRecordedCalls()
    await scenario.command("window move-to-workspace 6")

    #expect(steps(of: 2, in: scenario).isEmpty)
    #expect(scenario.isParked(2))
  }

  @Test func besideTheOtherDisplayItParksThereAtOnce() async {
    let scenario = await scenario(beside: true)
    await scenario.command("window move-to-workspace 6")

    #expect(steps(of: 2, in: scenario).isEmpty)
    #expect(scenario.isParked(2))
  }
}
