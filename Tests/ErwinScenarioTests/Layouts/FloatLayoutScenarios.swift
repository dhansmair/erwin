import CoreGraphics
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// The float layout places no window: each stays where the user puts it, parks with its
/// workspace and comes back there, and tiles again in another layout. Workspace 1 holds windows
/// 1 and 2, workspace 2 window 3.
@Suite("Layouts: float")
@MainActor
struct FloatLayoutScenarios {
  private let moved = CGRect(x: 300, y: 200, width: 400, height: 300)

  private func scenario() async -> Scenario {
    let scenario = await Scenario(workspaces: [1: [1, 2], 2: [3]])
    await scenario.command("layout set float")
    return scenario
  }

  @Test func choosingItMovesNoWindow() async {
    let scenario = await Scenario(workspaces: [1: [1, 2], 2: [3]])
    scenario.windowSystem.clearRecordedCalls()
    #expect(await scenario.command("layout set float") == .message("layout float"))
    #expect(scenario.windowSystem.moves.isEmpty)
  }

  @Test func aWindowMovedByHandStaysWhereItIs() async {
    let scenario = await scenario()
    await scenario.moveByHand(1, to: moved)
    await scenario.command("workspace retile")
    #expect(scenario.frame(of: 1) == moved)
  }

  @Test func leavingTheFloatLayoutTilesTheWindowsInListOrder() async {
    let scenario = await scenario()
    await scenario.moveByHand(1, to: moved)
    await scenario.command("layout set tall")
    #expect(scenario.frame(of: 1) == scenario.rect(.leftHalf))
    #expect(scenario.frame(of: 2) == scenario.rect(.rightHalf))
  }

  @Test func itsWindowsParkWithTheWorkspaceAndComeBackWhereTheyWere() async {
    let scenario = await scenario()
    await scenario.moveByHand(1, to: moved)
    let other = scenario.frame(of: 2)
    await scenario.command("workspace focus next")
    #expect(scenario.isParked(1) && scenario.isParked(2))
    await scenario.command("workspace focus prev")
    #expect(scenario.frame(of: 1) == moved)
    #expect(scenario.frame(of: 2) == other)
  }

  @Test func aSwipeParksThemTooAndBringsThemBack() async {
    let scenario = await scenario()
    await scenario.moveByHand(1, to: moved)
    await scenario.swipe(.left)
    #expect(scenario.isParked(1))
    await scenario.swipe(.right)
    #expect(scenario.frame(of: 1) == moved)
  }

  @Test func theWindowThatHadTheFocusGetsItBack() async {
    let scenario = await scenario()
    await scenario.focus(2)
    await scenario.command("workspace focus next")
    scenario.windowSystem.clearRecordedCalls()
    await scenario.command("workspace focus prev")
    #expect(scenario.windowSystem.focusCalls.last == WindowID(2))
  }

  @Test func aNewWindowStaysWhereItsAppOpenedIt() async {
    let scenario = await scenario()
    await scenario.open(makeWindow(id: 9, frame: moved))
    #expect(scenario.list(1).contains(9))
    #expect(scenario.frame(of: 9) == moved)
  }

  @Test func tilingOffBringsAParkedFloatWorkspaceBackWhereItsWindowsWere() async {
    let scenario = await scenario()
    await scenario.moveByHand(1, to: moved)
    await scenario.command("workspace focus next")
    await scenario.command("tiling off")
    #expect(scenario.frame(of: 1) == moved)
  }

  @Test func aRestartKeepsWhereAParkedFloatWorkspacesWindowsWere() async {
    let scenario = await scenario()
    await scenario.moveByHand(1, to: moved)
    await scenario.command("workspace focus next")
    let next = await scenario.restart()
    #expect(next.layout(1) == .float)
    await next.command("workspace focus prev")
    #expect(next.frame(of: 1) == moved)
  }

  @Test func afterTilingOffAndOnAParkedFloatWorkspacesWindowsStillFloat() async {
    let scenario = await scenario()
    await scenario.moveByHand(1, to: moved)
    await scenario.command("workspace focus next")
    await scenario.command("tiling off")
    await scenario.command("tiling on")
    #expect(scenario.list(2) == [3], "windows 1 and 2 float on the current workspace")
    #expect(scenario.frame(of: 1) == moved)
  }

  @Test func floatOffSaysTheLayoutTilesNoWindow() async {
    let scenario = await scenario()
    await scenario.focus(1)
    #expect(
      await scenario.command("window float off") == .message("the float layout tiles no window"))
  }

  @Test func theWindowListShowsItsWindowsAsFloated() async {
    let scenario = await scenario()
    let floated = scenario.windowList.filter(\.isFloated).map(\.id.rawValue)
    #expect(Set(floated) == [1, 2])
  }

  @Test func swapRefusesAsEveryWindowFloats() async {
    let scenario = await scenario()
    await scenario.focus(1)
    #expect(await scenario.command("window swap next") == .message("the focused window floats"))
    #expect(scenario.list(1) == [1, 2])
  }

  @Test func aResizeWithTheModifierResizesTheWindowFreely() async throws {
    let scenario = await scenario()
    let before = try #require(scenario.frame(of: 2))
    scenario.stacking.front = [2]
    scenario.windowSystem.clearRecordedCalls()
    // The upper left quarter of window 2: the left edge goes 40 left, the top 30 down.
    let start = CGPoint(x: before.minX + 50, y: before.minY + 50)
    scenario.pointer.beginGrab(.resize, at: start)
    scenario.pointer.moveGrab(to: CGPoint(x: start.x - 40, y: start.y + 30))
    scenario.pointer.endGrab(at: CGPoint(x: start.x - 40, y: start.y + 30))
    await scenario.harness.settle()
    #expect(scenario.windowSystem.moves.map(\.id) == [WindowID(2)])
    #expect(
      scenario.frame(of: 2)
        == CGRect(
          x: before.minX - 40, y: before.minY + 30, width: before.width + 40,
          height: before.height - 30))
  }

  @Test func aWindowFloatedInTheFloatLayoutStillFloatsInTall() async {
    let scenario = await scenario()
    await scenario.focus(2)
    let floats = scenario.frame(of: 2)
    await scenario.command("window float on")
    #expect(scenario.frame(of: 2) == floats, "there is no slot to float out of")
    await scenario.command("layout set tall")
    #expect(scenario.list(1) == [1])
    #expect(scenario.frame(of: 1) == scenario.rect(.full))
  }
}
