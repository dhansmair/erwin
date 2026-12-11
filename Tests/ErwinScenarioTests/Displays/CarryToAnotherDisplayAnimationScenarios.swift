import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// A window sent to the workspace on screen on another display is carried there: it travels
/// into its slot, landing last, while that display makes room and the one it left closes the
/// gap. The laptop (`main`) shows workspace 1 with windows 1, 2 and 3 in tall; the external
/// display above it (`secondary`) shows workspace 5 with window 11. Window 2 is sent there.
@Suite("Several displays: a window sent to the workspace on screen there is carried")
@MainActor
struct CarryToAnotherDisplayAnimationScenarios {
  private func scenario(retile milliseconds: Int = 250) async -> Scenario {
    var config = Config()
    config.animations.retile = milliseconds
    let scenario = await Scenario(
      displays: [FakeDisplays.main, FakeDisplays.secondary], workspaces: [1: [1, 2, 3], 5: [11]],
      config: config, animates: true)
    await scenario.focus(2)
    scenario.windowSystem.clearRecordedCalls()
    return scenario
  }

  private func steps(of window: UInt32, in scenario: Scenario) -> [CGRect] {
    scenario.windowSystem.frameSteps.filter { $0.id == WindowID(window) }.map(\.frame)
  }

  @Test(arguments: ["window move-to-workspace 5", "window move-to-display next"])
  func theWindowTravelsAcrossWhileBothDisplaysRetile(command: String) async {
    let scenario = await scenario()
    await scenario.command(command)

    let travel = steps(of: 2, in: scenario)
    #expect(travel.contains { $0.minY >= 0 }, "it moves on the laptop")
    #expect(travel.contains { $0.maxY <= 0 }, "and on the external display")
    #expect(!travel.contains { $0.minY < 0 && $0.maxY > 0 }, "it never straddles the border")
    #expect(FakeDisplays.secondary.visibleFrame.contains(scenario.frame(of: 2) ?? .zero))
    #expect(!steps(of: 11, in: scenario).isEmpty, "the external display makes room")
    #expect(!steps(of: 3, in: scenario).isEmpty, "the laptop closes the gap")
    #expect(scenario.frame(of: 3) == scenario.rect(.rightHalf))
    #expect(scenario.list(5) == [11, 2])
  }

  @Test func theOthersMoveFirstAndTheWindowLandsLast() async {
    let scenario = await scenario()
    await scenario.start("window move-to-workspace 5")
    await scenario.wait(.milliseconds(40))
    #expect(!steps(of: 11, in: scenario).isEmpty, "window 11 is making room")
    #expect(steps(of: 2, in: scenario).isEmpty, "the window waits")
    await scenario.runUntilQuiet()
    #expect(FakeDisplays.secondary.visibleFrame.contains(scenario.frame(of: 2) ?? .zero))
  }

  @Test func aZeroDurationMakesEveryWindowJump() async {
    let scenario = await scenario(retile: 0)
    await scenario.command("window move-to-workspace 5")

    #expect(steps(of: 2, in: scenario).isEmpty)
    #expect(FakeDisplays.secondary.visibleFrame.contains(scenario.frame(of: 2) ?? .zero))
    #expect(scenario.frame(of: 3) == scenario.rect(.rightHalf))
  }

  /// A floated window travels to where it floats there: the same place on that display, still
  /// floating, taking no slot.
  @Test func aFloatedWindowTravelsToWhereItFloatsThere() async {
    let scenario = await scenario()
    await scenario.command("window float on")
    let floated = scenario.frame(of: 2)
    scenario.windowSystem.clearRecordedCalls()
    await scenario.command("window move-to-workspace 5")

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
    #expect(scenario.list(5) == [11])
  }

  /// While the floated window is still on its way, the external display switches to workspace 6
  /// and back, or the window is carried on to workspace 6: it ends where it floats there, not
  /// where the next command caught it.
  @Test(arguments: [
    ["workspace focus 6", "workspace focus 5"], ["window move-to-workspace 6 --follow"],
  ])
  func aFloatedWindowCaughtMidwayEndsWhereItFloatsThere(then commands: [String]) async throws {
    let scenario = await scenario()
    await scenario.command("window float on")
    let floated = scenario.frame(of: 2)
    await scenario.start("window move-to-workspace 5 --follow")
    await scenario.wait(.milliseconds(200))
    let midway = try #require(scenario.windowSystem.windows.first { $0.id == WindowID(2) })
    let there = floated.map {
      DisplayGeometry.frame($0, carriedFrom: FakeDisplays.main, to: FakeDisplays.secondary)
    }
    #expect(midway.frame.maxY <= 0 && midway.frame != there, "on its way, on the external display")
    scenario.windowSystem.send(.updated(midway))
    await scenario.harness.settle()
    for command in commands { await scenario.command(command) }

    #expect(scenario.frame(of: 2) == there)
  }

  @Test func intoAScrollingLayoutTheWindowJumps() async {
    let scenario = await scenario()
    await scenario.focus(11)
    await scenario.command("layout set strip")
    await scenario.focus(2)
    scenario.windowSystem.clearRecordedCalls()
    await scenario.command("window move-to-workspace 5")

    #expect(steps(of: 2, in: scenario).isEmpty)
    #expect(scenario.list(5).contains(2))
  }

  /// A hotkey pressed within the 60 ms erwind waits before it follows a focus onto a parked
  /// workspace: the focused window, 4, is still parked on workspace 2. It isn't carried from its
  /// parking spot across the laptop; it goes there at once.
  @Test func aWindowNotOnScreenIsntCarried() async {
    var config = Config()
    config.animations.retile = 250
    let scenario = await Scenario(
      displays: [FakeDisplays.main, FakeDisplays.secondary],
      workspaces: [1: [1, 2, 3], 2: [4], 5: [11]], config: config, animates: true)
    scenario.windowSystem.send(.focused(WindowID(4)))
    await scenario.harness.settle()
    scenario.windowSystem.clearRecordedCalls()
    await scenario.command("window move-to-workspace 5")

    #expect(steps(of: 4, in: scenario).isEmpty)
    #expect(scenario.windowSystem.nudges.allSatisfy { $0.id != WindowID(4) })
    #expect(scenario.list(5).contains(4))
  }

  /// Window 1 landed off its slot (an app that sized itself) and keeps its slot through the move:
  /// it is put back into it with the others, as the jump's reconcile did.
  @Test func aWindowOutOfItsSlotIsPutBackIntoIt() async {
    let scenario = await scenario()
    let off = CGRect(x: 300, y: 200, width: 600, height: 500)
    scenario.windowSystem.offLandings[WindowID(1)] = off
    await scenario.command("workspace retile")
    #expect(scenario.frame(of: 1) == off)
    await scenario.focus(2)
    await scenario.command("window move-to-workspace 5")

    #expect(scenario.frame(of: 1) == scenario.rect(.leftHalf))
  }
}
