import CoreGraphics
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// `window move-to-workspace --follow`: the window stays in sight and travels to its slot on the
/// target workspace, resizing on the way, ahead of the workspaces sliding underneath it. Tall
/// with window 1 the main one and 2 and 3 stacked; 3 is sent to the next workspace, which holds 4.
@Suite("Workspaces: following a window to another workspace carries it")
@MainActor
struct CarryToWorkspaceAnimationScenarios {
  private func scenario(displays: [DisplayInfo] = [FakeDisplays.main]) async -> Scenario {
    let scenario = await Scenario(
      displays: displays, workspaces: [1: [1, 2, 3], 2: [4]], animates: true)
    await scenario.focus(3)
    scenario.windowSystem.clearRecordedCalls()
    return scenario
  }

  private func steps(of window: UInt32, in scenario: Scenario) -> [CGRect] {
    scenario.windowSystem.frameSteps.filter { $0.id == WindowID(window) }.map(\.frame)
  }

  @Test func theWindowTravelsOnScreenToItsNewSlot() async {
    let scenario = await scenario()
    await scenario.command("window move-to-workspace next --follow")
    let visible = FakeDisplays.main.visibleFrame
    let travel = steps(of: 3, in: scenario)

    #expect(!travel.isEmpty, "it moves along the way")
    #expect(travel.allSatisfy { visible.intersects($0) }, "it never leaves the screen")
    #expect(travel.contains { $0.size != scenario.rect(.rightBottom).size }, "it resizes")
    #expect(!scenario.isParked(3))
    #expect(scenario.isParked(1))
    #expect(!scenario.isParked(4))
  }

  @Test func theWindowArrivesBeforeTheWorkspacesDo() async {
    let scenario = await scenario()
    await scenario.start("window move-to-workspace next --follow")
    await scenario.wait(.milliseconds(170))
    let carried = steps(of: 3, in: scenario).last
    let page = scenario.windowSystem.nudges.last { $0.id == WindowID(4) }?.origin

    #expect(carried?.origin == scenario.rect(.rightHalf).origin, "the window is in its slot")
    #expect(page.map { $0.x > scenario.rect(.leftHalf).minX } == true, "window 4 is on its way")
    await scenario.runUntilQuiet()
  }

  @Test func aMoveBackMidwayTurnsTheWindowAroundFromWhereItIs() async throws {
    let scenario = await scenario()
    await scenario.start("window move-to-workspace next --follow")
    await scenario.wait(.milliseconds(60))
    let midway = steps(of: 3, in: scenario).last
    let mainMidway = scenario.windowSystem.nudges.last { $0.id == WindowID(1) }?.origin
    scenario.windowSystem.clearRecordedCalls()
    await scenario.command("window move-to-workspace prev --follow")
    let mainBack = scenario.windowSystem.nudges.first { $0.id == WindowID(1) }?.origin

    let firstSlot = scenario.rect(.rightHalf)
    #expect(midway.map { $0 != firstSlot && $0 != scenario.rect(.rightBottom) } == true)
    #expect(
      !scenario.windowSystem.moves.contains { $0.id == WindowID(3) && $0.frame == firstSlot },
      "it doesn't jump to where the first move was taking it")
    let back = steps(of: 3, in: scenario)
    #expect(back.first.map { abs($0.minY - (midway?.minY ?? 0)) < 200 } == true)
    let mainOut = try #require(mainMidway)
    let mainIn = try #require(mainBack)
    #expect(
      abs(mainOut.x - mainIn.x) < 200,
      "the main window comes back from where it was on its way out, not from its parking spot")
    #expect(scenario.frame(of: 3) == scenario.rect(.rightBottom))
    #expect(scenario.list(1) == [1, 2, 3])
    #expect(scenario.isParked(4))
  }

  /// Workspace 1 holds window 1 and window 2, floated; window 4 goes there from workspace 2 and
  /// back before the first slide is done, while macOS reports window 2 on its way in.
  @Test func aFloatedWindowCaughtMidwayKeepsWhereItFloats() async throws {
    let scenario = await Scenario(workspaces: [1: [1, 2], 2: [3, 4]], animates: true)
    await scenario.focus(2)
    await scenario.command("window float on")
    let floated = CGRect(x: 600, y: 200, width: 500, height: 400)
    await scenario.moveByHand(2, to: floated)
    await scenario.command("workspace focus 2")
    await scenario.focus(4)
    await scenario.start("window move-to-workspace 1 --follow")
    await scenario.wait(.milliseconds(190))
    let midway = try #require(scenario.windowSystem.windows.first { $0.id == WindowID(2) })
    #expect(midway.frame != floated && !scenario.isParked(2))
    scenario.windowSystem.send(.updated(midway))
    await scenario.harness.settle()
    await scenario.command("window move-to-workspace 2 --follow")
    await scenario.command("workspace focus 1")

    #expect(scenario.frame(of: 2) == floated)
  }

  @Test func besideADisplayToTheRightEverythingJumps() async {
    let scenario = await scenario(displays: [FakeDisplays.main, FakeDisplays.right])
    await scenario.command("window move-to-workspace next --follow")

    #expect(steps(of: 3, in: scenario).isEmpty)
    #expect(!scenario.isParked(3))
    #expect(scenario.isParked(1))
  }
}
