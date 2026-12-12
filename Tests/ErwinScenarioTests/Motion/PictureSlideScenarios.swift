import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// `slides.mode = "pictures"`: a workspace switch covers the display with pictures, places the
/// windows under them, slides the pictures and lifts.
@Suite("Slides: pictures")
@MainActor
struct PictureSlideScenarios {
  private static var pictures: Config {
    var config = Config()
    config.slides.mode = .pictures
    return config
  }

  private func scenario(
    _ workspaces: [Int: [UInt32]] = [1: [1, 2], 2: [3]],
    displays: [DisplayInfo] = [FakeDisplays.main],
    config: Config = pictures
  ) async -> Scenario {
    let scenario = await Scenario(displays: displays, workspaces: workspaces, config: config)
    scenario.windowSystem.clearRecordedCalls()
    return scenario
  }

  @Test func theWindowsArePlacedUnderThePanelThenThePicturesSlideAndItLifts() async {
    let scenario = await scenario()
    var stepsAtEachMove: [Int] = []
    scenario.windowSystem.onWrite = { stepsAtEachMove.append(scenario.slides.steps.count) }
    #expect(await scenario.command("workspace focus next") == .message("workspace 2"))
    #expect(scenario.slides.steps.dropFirst() == [.slide, .lift])
    #expect(!stepsAtEachMove.isEmpty)
    #expect(stepsAtEachMove.allSatisfy { $0 == 1 }, "every move between the cover and the slide")
    #expect(scenario.isParked(1))
    #expect(scenario.isParked(2))
    #expect(scenario.frame(of: 3) == scenario.rect(.full))
  }

  @Test func theSlideHasTheLeavingWindowsWhereTheyWereAndTheEnteringOnesInTheirSlots() async {
    let scenario = await scenario()
    let leaving = [scenario.frame(of: 1), scenario.frame(of: 2)]
    await scenario.command("workspace focus next")
    let slide = try? #require(scenario.slides.covered.first)
    #expect(slide?.leaving.map(\.frame) == leaving.compactMap { $0 })
    #expect(slide?.entering == [Placement(id: WindowID(3), frame: scenario.rect(.full))])
    #expect(
      slide?.leavingMotion.endOffset == CGVector(dx: -FakeDisplays.main.visibleFrame.width, dy: 0))
  }

  @Test func theModelIsAtTheTargetBeforeAnyWindowMoves() async {
    let scenario = await scenario()
    scenario.slides.holdsCover = true
    #expect(await scenario.start("workspace focus next") == .message("workspace 2"))
    await scenario.runUntilQuiet()
    #expect(scenario.shown == [2])
    #expect(scenario.windowSystem.moves.isEmpty, "nothing moves before the panel is up")
    scenario.slides.releaseCover()
    await scenario.runUntilQuiet()
    #expect(scenario.isParked(1))
  }

  @Test func aWindowOfTheSlideKeepsItsWorkspaceWhileThePicturesAreTaken() async {
    let scenario = await scenario(displays: [FakeDisplays.main, FakeDisplays.right])
    scenario.slides.holdsCover = true
    await scenario.start("workspace focus next")
    await scenario.moveByHand(3, to: CGRect(x: 2000, y: 100, width: 500, height: 400))
    #expect(scenario.workspaces[3] == 2)
    scenario.slides.releaseCover()
    await scenario.runUntilQuiet()
    #expect(scenario.frame(of: 3) == scenario.rect(.full))
  }

  @Test func withWindowsTheWindowsSlideAsBefore() async {
    let scenario = await scenario(config: Config())
    await scenario.command("workspace focus next")
    #expect(scenario.slides.steps.isEmpty)
    #expect(scenario.slides.permissionPrompts == 0)
    #expect(scenario.isParked(1))
  }

  @Test func besideAnotherDisplayTheSwitchSlides() async {
    let scenario = await scenario(displays: [FakeDisplays.main, FakeDisplays.right])
    await scenario.command("workspace focus next")
    #expect(scenario.slides.steps.dropFirst() == [.slide, .lift])
    #expect(scenario.isParked(1))
    #expect(scenario.frame(of: 3) == scenario.rect(.full))
  }

  @Test func withoutThePermissionTheWindowsSlideAndItIsAskedForOnce() async {
    let scenario = await scenario()
    scenario.slides.canTakePictures = false
    await scenario.command("workspace focus next")
    await scenario.command("workspace focus prev")
    #expect(scenario.slides.steps.isEmpty)
    #expect(scenario.isParked(3))
    #expect(scenario.slides.permissionPrompts == 2, "macOS shows its prompt only the first time")
    #expect(scenario.notifier.posted == [.slidePicturesNeedRestart])
  }

  @Test func whenThePicturesCantBeTakenTheWindowsSlide() async {
    let scenario = await scenario()
    scenario.slides.canCover = false
    await scenario.command("workspace focus next")
    #expect(scenario.slides.steps.count == 1)
    #expect(scenario.isParked(1))
    #expect(scenario.isParked(2))
    #expect(scenario.frame(of: 3) == scenario.rect(.full))
  }

  @Test func aSwitchWhileThePicturesAreTakenPlacesTheFirstAndStartsFromItsTarget() async {
    let scenario = await scenario([1: [1], 2: [2], 3: [3]])
    scenario.slides.holdsCover = true
    await scenario.start("workspace focus next")
    await scenario.runUntilQuiet()
    #expect(scenario.windowSystem.moves.isEmpty, "no reconcile moved a window meanwhile")
    scenario.slides.holdsCover = false
    #expect(await scenario.command("workspace focus next") == .message("workspace 3"))
    #expect(scenario.slides.steps.count == 5)
    #expect(scenario.slides.steps[1] == .lift)
    #expect(scenario.slides.covered.last?.leaving.map(\.id) == [WindowID(2)])
    #expect(scenario.isParked(1))
    #expect(scenario.isParked(2))
    #expect(scenario.frame(of: 3) == scenario.rect(.full))
  }

  @Test func aSwitchWhileThePicturesSlideLiftsAtOnce() async {
    let scenario = await scenario([1: [1], 2: [2], 3: [3]])
    scenario.slides.holdsSlide = true
    await scenario.start("workspace focus next")
    await scenario.runUntilQuiet()
    scenario.slides.holdsSlide = false
    await scenario.command("workspace focus next")
    #expect(scenario.slides.steps.dropFirst().prefix(2) == [.slide, .lift])
    #expect(scenario.slides.steps.last == .lift)
    #expect(scenario.frame(of: 3) == scenario.rect(.full))
  }

  @Test func followingAWindowSlidesTheWindows() async {
    let scenario = await scenario()
    await scenario.focus(1)
    await scenario.command("window move-to-workspace next --follow")
    #expect(scenario.slides.steps.isEmpty)
    #expect(scenario.shown == [2])
    #expect(scenario.workspaces == [1: 2, 2: 1, 3: 2])
  }

  @Test func followingAWindowEndsAPictureSlideUnderWay() async {
    let scenario = await scenario()
    scenario.slides.holdsCover = true
    await scenario.start("workspace focus next")
    await scenario.focus(3)
    await scenario.command("window move-to-workspace prev --follow")
    #expect(scenario.slides.steps.count == 2)
    #expect(scenario.slides.steps.last == .lift)
    #expect(scenario.shown == [1])
    #expect(scenario.workspaces == [1: 1, 2: 1, 3: 1])
  }

  @Test func theOverviewOpeningEndsTheSlideFirst() async {
    let scenario = await scenario()
    scenario.slides.holdsCover = true
    await scenario.start("workspace focus next")
    await scenario.runUntilQuiet()
    await scenario.command("overview show")
    #expect(scenario.slides.steps.last == .lift)
    #expect(!scenario.slides.isCovering)
    #expect(scenario.overview.isShown)
    #expect(scenario.isParked(1))
  }

  @Test func theGroupsScaleAsTheConfigSays() async {
    var config = Self.pictures
    config.slides.scale = 0.75
    let scenario = await scenario(config: config)
    await scenario.command("workspace focus next")
    #expect(scenario.slides.covered.first?.leavingMotion.endScale == 0.75)
    #expect(scenario.slides.covered.first?.enteringMotion.startScale == 0.75)
  }

  @Test func thePresenterKnowsEveryTrackedWindowSoItLeavesThemToTheSlide() async {
    let scenario = await scenario([1: [1, 2], 2: [3], 3: [4]])
    await scenario.command("workspace focus next")
    #expect(scenario.slides.covered.first?.tracked == Set([1, 2, 3, 4].map(WindowID.init)))
  }

  @Test func eachGroupIsInTheWindowServersStackingOrder() async {
    let scenario = await scenario([1: [1, 2, 4], 2: [3]])
    scenario.stacking.front = [2, 4]
    await scenario.command("workspace focus next")
    #expect(scenario.slides.covered.first?.leaving.map(\.id) == [2, 4, 1].map(WindowID.init))
  }
}
