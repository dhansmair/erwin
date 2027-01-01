import CoreGraphics
import ErwinCore
import ErwinProtocol
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// The strip layout on the primary display: three half windows, two in view at a time.
@Suite("Strip layout")
@MainActor
struct StripScenarios {
  /// Where the two windows in view go: the same halves as `tall` with two windows.
  private let halves = TallLayout().frames(count: 2, in: FakeDisplays.main.visibleFrame)

  /// Windows 1, 2 and 3 (or `ids`) in the strip, window 1 focused.
  private func strip(
    _ ids: [UInt32] = [1, 2, 3], displays: [DisplayInfo] = [FakeDisplays.main]
  ) async -> Scenario {
    let scenario = await Scenario(openAtStart: spread(ids), displays: displays)
    await scenario.focus(1)
    await scenario.command("layout set strip")
    scenario.windowSystem.clearRecordedCalls()
    return scenario
  }

  @Test func theWindowsThatDoNotFitWaitParked() async {
    let scenario = await strip()
    #expect(scenario.frame(of: 1) == halves[0])
    #expect(scenario.frame(of: 2) == halves[1])
    #expect(scenario.isParked(3))
    #expect(scenario.workspaces == [1: 1, 2: 1, 3: 1], "a parked window stays on its workspace")
  }

  @Test func focusingAWindowOutOfViewScrollsToIt() async {
    let scenario = await strip()
    await scenario.command("window focus next")
    #expect(scenario.isParked(3), "window 2 was in view already")
    #expect(await scenario.command("window focus next") == .ok)
    #expect(scenario.isParked(1))
    #expect(scenario.frame(of: 2) == halves[0])
    #expect(scenario.frame(of: 3) == halves[1])
    #expect(scenario.focused == 3)
  }

  @Test func clickingAWindowOutOfViewScrollsToIt() async {
    let scenario = await strip()
    await scenario.focus(3)
    #expect(scenario.isParked(1))
    #expect(scenario.frame(of: 3) == halves[1])
  }

  /// Window 1 a full column, then window 2 a half one, and window 2 clicked: it hangs past the
  /// right edge, so the view scrolls just far enough.
  private func fullThenHalfFocused(displays: [DisplayInfo] = [FakeDisplays.main]) async
    -> Scenario
  {
    let scenario = await strip([1, 2], displays: displays)
    await scenario.command("window grow")
    await scenario.focus(2)
    return scenario
  }

  @Test func clickingAColumnPastTheRightEdgeEndsItThere() async {
    let scenario = await fullThenHalfFocused()
    #expect(scenario.frame(of: 2) == halves[1])
    #expect(scenario.frame(of: 1)?.maxX == halves[0].maxX, "the full window is cut")
    #expect((scenario.frame(of: 1)?.minX ?? 0) < halves[0].minX)
  }

  @Test func clickingAColumnPastTheRightEdgeScrollsNoFurtherThanItNeeds() async {
    let scenario = await strip()
    await scenario.command("window grow")
    await scenario.focus(2)
    #expect(scenario.frame(of: 2) == halves[1])
    #expect(scenario.frame(of: 1)?.maxX == halves[0].maxX, "cut, though 2 and 3 fill the view")
    #expect(scenario.isParked(3))
  }

  @Test func focusingTheCutColumnStartsTheViewAtIt() async {
    let scenario = await fullThenHalfFocused()
    await scenario.command("window focus prev")
    #expect(scenario.frame(of: 1) == FakeDisplays.main.visibleFrame)
    #expect(scenario.isParked(2))
  }

  @Test func aDisplayOnTheLeftParksTheCutColumn() async {
    let left = DisplayInfo(
      id: 4, frame: CGRect(x: -1920, y: 0, width: 1920, height: 1080),
      visibleFrame: CGRect(x: -1920, y: 0, width: 1920, height: 1080))
    let scenario = await fullThenHalfFocused(displays: [FakeDisplays.main, left])
    #expect(scenario.frame(of: 2) == halves[1])
    #expect(scenario.isParked(1), "it would reach onto the display on the left")
  }

  @Test func switchingWorkspacesLeavesWindowsOutOfViewParked() async {
    let scenario = await strip()
    await scenario.command("workspace focus next")
    await scenario.command("workspace focus prev")
    #expect(!scenario.windowSystem.moves.contains { $0.id == WindowID(3) }, "it never moved")
    #expect(scenario.isParked(3))
    #expect(scenario.frame(of: 1) == halves[0])
  }

  @Test func aWindowOutOfViewStaysOnItsWorkspaceBesideAnotherDisplay() async {
    // Window 3 waits out of view at the laptop's left edge, away from the display to the right.
    let scenario = await strip(displays: [FakeDisplays.main, FakeDisplays.right])
    await scenario.command("workspace retile")
    #expect(scenario.workspaces[3] == 1)
    #expect(scenario.isParked(3))
  }

  @Test func tilingOffBringsWindowsOutOfViewBack() async {
    let scenario = await strip()
    await scenario.command("tiling off")
    #expect(scenario.frame(of: 3) == ManagerHarness.originalFrame(index: 2))
    #expect(scenario.frame(of: 1) == halves[0], "windows in view stay")
  }

  @Test func aRestartKeepsTheView() async {
    let scenario = await strip()
    await scenario.focus(3)
    let next = await scenario.restart()
    #expect(next.windowSystem.moves.isEmpty, "every window is already where it belongs")
    await next.command("workspace retile")
    #expect(next.isParked(1))
    #expect(next.frame(of: 3) == halves[1])
  }

  // MARK: - Shrink and grow

  @Test func growMakesAFullWindowThatFillsTheViewAlone() async {
    let scenario = await strip()
    #expect(await scenario.command("window grow") == .message("full"))
    #expect(scenario.frame(of: 1) == FakeDisplays.main.visibleFrame)
    #expect(scenario.isParked(2))
    #expect(scenario.isParked(3))
  }

  @Test func shrinkPullsTheNextWindowIntoTheColumn() async {
    let scenario = await strip()
    #expect(
      await scenario.command("window shrink") == .message("half, 1st of 2 in its column"))
    let top = scenario.frame(of: 1)
    #expect(top?.minX == scenario.frame(of: 2)?.minX)
    #expect(top?.maxY == scenario.frame(of: 2)?.minY, "window 2 goes below window 1")
    #expect(scenario.frame(of: 3) == halves[1], "window 3 comes into view beside them")
  }

  @Test func threeWindowsShareAColumnAThirdHighEach() async {
    let scenario = await strip()
    await scenario.command("window shrink")
    #expect(
      await scenario.command("window shrink") == .message("half, 1st of 3 in its column"))
    let frames = [1, 2, 3].compactMap { scenario.frame(of: $0) }
    #expect(frames.count == 3)
    #expect(frames.allSatisfy { $0.minX == halves[0].minX && $0.width == halves[0].width })
    #expect(frames.map(\.height).allSatisfy { abs($0 - halves[0].height / 3) <= 1 })
  }

  @Test func growLetsTheBottomWindowOutAgain() async {
    let scenario = await strip()
    await scenario.command("window shrink")
    #expect(await scenario.command("window grow") == .message("half"))
    #expect(scenario.frame(of: 1) == halves[0])
    #expect(scenario.frame(of: 2) == halves[1])
  }

  @Test func theLastColumnHasNothingToPullIn() async {
    let scenario = await strip()
    await scenario.focus(3)
    #expect(
      await scenario.command("window shrink")
        == .message("there is no window after this column to pull in"))
  }

  @Test func shrinkAndGrowWorkOnlyInTheStrip() async {
    let scenario = await Scenario(openAtStart: spread([1, 2]))
    await scenario.focus(1)
    #expect(
      await scenario.command("window grow")
        == .message("grow works in the strip and pages layouts, and this workspace is tall"))
    #expect(scenario.frame(of: 1) == halves[0])
  }

  @Test func aSwapMovesWindowsThroughTheColumns() async {
    let scenario = await strip()
    await scenario.command("window shrink")
    await scenario.focus(2)
    await scenario.command("window swap next")
    #expect(scenario.frame(of: 3)?.minY == scenario.frame(of: 1)?.maxY, "3 takes 2's place below 1")
    #expect(scenario.frame(of: 2) == halves[1], "and 2 the column of its own")
  }

  @Test func aSwapStopsAtTheEndsOfTheStrip() async {
    let scenario = await strip()
    scenario.windowSystem.clearRecordedCalls()
    let end = Response.message("there is nowhere to go on that side")
    #expect(await scenario.command("window swap prev") == end)
    await scenario.command("window focus prev")
    await scenario.runUntilQuiet()
    let order = scenario.list(1)
    #expect(await scenario.command("window swap next") == end)
    #expect(scenario.list(1) == order)
  }

  @Test func aNewWindowOpensAfterTheFocusedColumn() async {
    let scenario = await strip()
    await scenario.command("window shrink")
    await scenario.open(makeWindow(id: 9))
    #expect(scenario.frame(of: 1)?.maxY == scenario.frame(of: 2)?.minY, "the column stays")
    #expect(scenario.frame(of: 9) == halves[1])
    #expect(scenario.isParked(3))
  }

  @Test func shrinkNeedsAFocusedTiledWindow() async {
    let scenario = await Scenario(openAtStart: spread([1, 2]))
    await scenario.command("layout set strip")
    #expect(await scenario.command("window shrink") == .declined("the focused window is not tiled"))
  }

  // MARK: - Scrolling

  /// Windows 1, 2 and 3 in the strip, window 2 focused, and animations of three frames of 16 ms:
  /// two steps, then the final placement.
  private func animated() async -> Scenario {
    let scenario = await Scenario(
      openAtStart: spread([1, 2, 3]), animates: true, slide: .milliseconds(48),
      frameInterval: .milliseconds(16))
    await scenario.focus(2)
    await scenario.command("layout set strip")
    scenario.windowSystem.clearRecordedCalls()
    return scenario
  }

  private func steps(of window: UInt32, in scenario: Scenario) -> [CGFloat] {
    scenario.windowSystem.nudges.filter { $0.id == WindowID(window) }.map(\.origin.x)
  }

  @Test func shrinkSlidesTheWindowsIntoTheirNewSlots() async {
    let scenario = await animated()
    #expect(
      await scenario.command("window shrink") == .message("half, 1st of 2 in its column"))
    #expect(
      scenario.windowSystem.frameSteps.contains { $0.id == WindowID(2) }, "it shrinks on the way")
    #expect(!steps(of: 3, in: scenario).isEmpty, "it slides in")
    let sizedWhileParked = scenario.windowSystem.moves.first { $0.id == WindowID(3) }
    #expect(sizedWhileParked?.frame.size == scenario.frame(of: 3)?.size)
    #expect(
      sizedWhileParked.map { Parking.isParked($0.frame, on: FakeDisplays.main) } == true,
      "sized while parked")
  }

  @Test func focusingAWindowOutOfViewSlidesTheStrip() async throws {
    let scenario = await animated()
    let parked = try #require(scenario.frame(of: 3))
    await scenario.start("window focus next")
    #expect(scenario.frame(of: 3)?.origin == parked.origin, "it starts where it is parked")
    await scenario.runUntilQuiet()
    let steps = steps(of: 3, in: scenario)
    #expect(steps.count == 2)
    #expect(steps == steps.sorted(by: >), "it comes in from the right")
    #expect(scenario.harness.everyPositionIsAllowed())
    #expect(scenario.isParked(1))
    #expect(scenario.frame(of: 2) == halves[0])
    #expect(scenario.frame(of: 3) == halves[1])
  }

  @Test func theFocusEventOfAScrollLetsItRunOn() async {
    let scenario = await animated()
    await scenario.start("window focus next")
    scenario.windowSystem.send(.focused(WindowID(3)))
    await scenario.harness.settle()
    #expect(scenario.frame(of: 3) != halves[1], "still sliding")
    await scenario.runUntilQuiet()
    #expect(steps(of: 3, in: scenario).count == 2, "the slide ran on, step by step")
    #expect(scenario.frame(of: 3) == halves[1])
  }

  @Test func clickingAWindowOutOfViewSlidesTheStrip() async {
    let scenario = await animated()
    await scenario.focus(3)
    #expect(!steps(of: 3, in: scenario).isEmpty)
    #expect(scenario.frame(of: 3) == halves[1])
  }
}
