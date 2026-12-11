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

  /// A floated window floats at the same place on the next workspace: it stays where it is
  /// while the workspaces slide underneath.
  @Test func aFloatedWindowStaysWhereItFloatsOverTheSlide() async {
    let scenario = await scenario()
    await scenario.command("window float on")
    let floated = scenario.frame(of: 3)
    scenario.windowSystem.clearRecordedCalls()
    await scenario.command("window move-to-workspace next --follow")

    let moved =
      scenario.windowSystem.nudges.filter { $0.id == WindowID(3) }.map(\.origin)
      + steps(of: 3, in: scenario).map(\.origin)
    #expect(moved.allSatisfy { $0 == floated?.origin }, "it doesn't slide with the page")
    #expect(scenario.isParked(1))
    #expect(scenario.frame(of: 3) == floated)
    #expect(scenario.isFloated(3))
  }

  @Test func theWorkspacesStartFirstAndTheWindowLandsLast() async {
    let scenario = await scenario()
    await scenario.start("window move-to-workspace next --follow")
    await scenario.wait(.milliseconds(40))
    let page = scenario.windowSystem.nudges.last { $0.id == WindowID(4) }?.origin
    #expect(page.map { $0.x < FakeDisplays.main.visibleFrame.maxX } == true, "4 is coming in")
    #expect(steps(of: 3, in: scenario).isEmpty, "the window waits, and isn't asked to")
    await scenario.wait(.milliseconds(180))
    let carried = steps(of: 3, in: scenario).last
    #expect(carried.map { $0 != scenario.rect(.rightHalf) } == true, "still on its way")
    #expect(
      scenario.windowSystem.nudges.last { $0.id == WindowID(4) }?.origin
        == scenario.rect(.leftHalf).origin)
    await scenario.runUntilQuiet()
    #expect(scenario.frame(of: 3) == scenario.rect(.rightHalf))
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

  /// The other order: workspace 2 shows windows 1, 2 and 3, and 3 goes to workspace 1, which
  /// holds 4 and comes in from the left; moved back while 4 is on its way in, 4 goes out again
  /// to the left, all the way, from where it is.
  @Test func aMoveBackTheOtherWayTakesTheWindowsOutFromWhereTheyAre() async throws {
    let scenario = await Scenario(workspaces: [1: [4], 2: [1, 2, 3]], animates: true)
    await scenario.command("workspace focus 2")
    await scenario.focus(3)
    await scenario.start("window move-to-workspace prev --follow")
    await scenario.wait(.milliseconds(150))
    let midway = try #require(scenario.windowSystem.nudges.last { $0.id == WindowID(4) }?.origin)
    scenario.windowSystem.clearRecordedCalls()
    await scenario.command("window move-to-workspace next --follow")

    let out = scenario.windowSystem.nudges.filter { $0.id == WindowID(4) }.map(\.origin.x)
    let visible = FakeDisplays.main.visibleFrame
    #expect(out.first.map { abs($0 - midway.x) < 200 } == true, "from where it was")
    #expect(out.allSatisfy { $0 <= midway.x }, "only further out to the left")
    #expect(out.last.map { $0 < visible.minX } == true, "out of sight before it parks")
    #expect(scenario.isParked(4))
    #expect(scenario.list(2) == [1, 2, 3])
  }

  /// A swap's retile under way is finished first, as before any command: only a workspace slide
  /// is taken over. Windows 2 and 3 trade places, and 2 is sent on before they are done.
  @Test func aSwapUnderWayIsFinishedFirst() async {
    let scenario = await scenario()
    await scenario.focus(2)
    await scenario.start("window swap next")
    await scenario.wait(.milliseconds(60))
    scenario.windowSystem.clearRecordedCalls()
    await scenario.command("window move-to-workspace next --follow")

    #expect(
      scenario.windowSystem.moves.contains {
        $0.id == WindowID(3) && $0.frame == scenario.rect(.rightTop)
      }, "the swap put 3 in its slot")
  }

  /// Window 3 is carried on to workspace 3 (holding 5) while the slide to workspace 2 is under
  /// way: workspace 1's windows, still partly in sight, finish their way out with the page.
  @Test func aCarryOnwardLetsTheWindowsLeftBehindFinishSlidingOut() async {
    let scenario = await Scenario(workspaces: [1: [1, 2, 3], 2: [4], 3: [5]], animates: true)
    await scenario.focus(3)
    await scenario.start("window move-to-workspace next --follow")
    await scenario.wait(.milliseconds(120))
    scenario.windowSystem.clearRecordedCalls()
    await scenario.command("window move-to-workspace next --follow")

    #expect(
      scenario.windowSystem.nudges.contains { $0.id == WindowID(1) }, "it goes on sliding out")
    #expect(scenario.isParked(1))
    #expect(scenario.list(3) == [5, 3])
  }

  @Test func besideADisplayToTheRightEverythingJumps() async {
    let scenario = await scenario(displays: [FakeDisplays.main, FakeDisplays.right])
    await scenario.command("window move-to-workspace next --follow")

    #expect(steps(of: 3, in: scenario).isEmpty)
    #expect(!scenario.isParked(3))
    #expect(scenario.isParked(1))
  }
}
