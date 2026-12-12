import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// `slides.mode = "pictures"`: a swipe along the row moves pictures over a panel, and the windows
/// only move under it. Windows 1 and 2 on workspace 1, window 3 on workspace 2. With the default
/// `swipe-distance` of 0.3, a swipe of 0.15 trackpad widths moves the content half a display.
@Suite("Workspaces: trackpad swipe with pictures")
@MainActor
struct PictureSwipeScenarios {
  private static var pictures: Config {
    var config = Config()
    config.slides.mode = .pictures
    return config
  }

  private func scenario(config: Config = pictures) async -> Scenario {
    let scenario = await Scenario(
      displays: [FakeDisplays.main], workspaces: [1: [1, 2], 2: [3]], config: config)
    scenario.windowSystem.clearRecordedCalls()
    return scenario
  }

  private func swipe(_ updates: SwipeUpdate..., in scenario: Scenario) async {
    for update in updates { scenario.pointer.swipe(update) }
    await scenario.runUntilQuiet()
  }

  private func shows(_ steps: [FakeSlidePresenter.Step]) -> [Double] {
    steps.compactMap { if case .show(let progress) = $0 { progress } else { nil } }
  }

  @Test func thePicturesFollowTheFingersWithTheNextWorkspacesWindowsUnderThePanel() async {
    let scenario = await scenario()
    await swipe(.began, .moved(offset: -0.15), in: scenario)
    #expect(scenario.slides.covered.count == 1)
    #expect(scenario.slides.steps.contains { if case .reveal = $0 { true } else { false } })
    #expect(shows(scenario.slides.steps).last == 0.5)
    #expect(scenario.frame(of: 3) == scenario.rect(.full), "in its slot, under the panel")
    #expect(scenario.isParked(1))
    #expect(scenario.isParked(2))
    #expect(scenario.windowSystem.nudges.isEmpty, "no window follows the fingers")
    #expect(scenario.shown == [1], "nothing is decided before the release")
  }

  @Test func nothingMovesBeforeThePanelIsUp() async {
    let scenario = await scenario()
    scenario.slides.holdsCover = true
    await swipe(.began, .moved(offset: -0.15), in: scenario)
    #expect(scenario.windowSystem.moves.isEmpty)
    scenario.slides.releaseCover()
    await scenario.runUntilQuiet()
    #expect(shows(scenario.slides.steps) == [0], "the screen as it is, wherever the fingers are")
    #expect(scenario.frame(of: 3) == scenario.rect(.full))
  }

  @Test func aReleasePastHalfwaySettlesOnTheNextWorkspaceAndLifts() async {
    let scenario = await scenario()
    await swipe(.began, .moved(offset: -0.18), .ended(velocity: 0), in: scenario)
    #expect(scenario.shown == [2])
    #expect(scenario.slides.steps.suffix(2) == [.settle(progress: 1), .lift])
    #expect(scenario.frame(of: 3) == scenario.rect(.full))
    #expect(scenario.isParked(1))
    #expect(scenario.windowSystem.focusCalls.last == WindowID(3))
  }

  @Test func aSwipeThatWentTheWholeWayLiftsWithoutSettling() async {
    let scenario = await scenario()
    await swipe(.began, .moved(offset: -0.4), .ended(velocity: 0), in: scenario)
    #expect(scenario.shown == [2])
    #expect(!scenario.slides.steps.contains { if case .settle = $0 { true } else { false } })
    #expect(scenario.slides.steps.last == .lift)
    #expect(scenario.frame(of: 3) == scenario.rect(.full))
  }

  @Test func aSwipeOntoAnotherWorkspaceShowsItsNumberWhenTheNoticeIsOn() async {
    var config = Self.pictures
    config.workspaces.showsNotice = true
    let scenario = await scenario(config: config)
    await swipe(.began, .moved(offset: -0.18), .ended(velocity: 0), in: scenario)
    #expect(scenario.screenNotice.shown.map(\.text) == ["Workspace 2"])
  }

  @Test func aReleaseBeforeHalfwayGoesBackWithTheWindowsBack() async {
    let scenario = await scenario()
    let before = [scenario.frame(of: 1), scenario.frame(of: 2)]
    await swipe(.began, .moved(offset: -0.06), .ended(velocity: 0), in: scenario)
    #expect(scenario.shown == [1])
    #expect(scenario.slides.steps.suffix(2) == [.settle(progress: 0), .lift])
    #expect([scenario.frame(of: 1), scenario.frame(of: 2)] == before)
    #expect(scenario.isParked(3))
  }

  @Test func aCommandDuringTheSwipePutsTheWindowsBackAndLifts() async {
    let scenario = await scenario()
    let before = [scenario.frame(of: 1), scenario.frame(of: 2)]
    await swipe(.began, .moved(offset: -0.15), in: scenario)
    scenario.slides.holdsSlide = true
    await scenario.command("layout set tall")
    #expect(scenario.slides.steps.last == .lift)
    #expect(!scenario.slides.isCovering)
    #expect([scenario.frame(of: 1), scenario.frame(of: 2)] == before)
    #expect(scenario.isParked(3))
  }

  @Test func aCommandDuringTheSwipePutsTheWindowsBackBeforeThePanelLifts() async {
    let scenario = await scenario()
    await swipe(.began, .moved(offset: -0.15), in: scenario)
    var wasParkedAtLift: Bool?
    scenario.slides.onLift = { wasParkedAtLift = scenario.isParked(3) }
    await scenario.command("layout set tall")
    #expect(wasParkedAtLift == true, "the next workspace's window never shows")
  }

  @Test func aPanelLiftedMidSwipeEndsItWithTheWindowsBack() async {
    let scenario = await scenario()
    let before = [scenario.frame(of: 1), scenario.frame(of: 2)]
    await swipe(.began, .moved(offset: -0.15), in: scenario)
    scenario.slides.lift()
    await swipe(.moved(offset: -0.16), in: scenario)
    #expect([scenario.frame(of: 1), scenario.frame(of: 2)] == before)
    #expect(scenario.isParked(3))
    #expect(scenario.harness.manager.pictureSwipe == nil, "drags aren't held up")
  }

  @Test func withoutPicturesTheWindowsFollowTheFingers() async {
    let scenario = await scenario()
    scenario.slides.canCover = false
    await swipe(.began, .moved(offset: -0.15), in: scenario)
    #expect(!scenario.windowSystem.nudges.isEmpty, "the windows' swipe took over")
    await swipe(.ended(velocity: 0), in: scenario)
    #expect(scenario.shown == [2])
    #expect(scenario.frame(of: 3) == scenario.rect(.full))
  }

  @Test func fingersLiftedBeforeThePanelIsUpEndTheWindowsSwipe() async {
    let scenario = await scenario()
    scenario.slides.holdsCover = true
    await swipe(.began, .moved(offset: -0.18), .ended(velocity: 0), in: scenario)
    #expect(scenario.slides.steps.last == .lift)
    #expect(scenario.shown == [2])
    #expect(scenario.frame(of: 3) == scenario.rect(.full))
  }

  private static var verticalPictures: Config {
    var config = pictures
    config.workspaces.axis = .vertical
    return config
  }

  @Test func oneAboveTheOtherThePicturesFollowFingersGoingUpAndSettleOnTheNext() async {
    let scenario = await scenario(config: Self.verticalPictures)
    await scenario.beginSwipe(.upward)
    await swipe(.verticalMoved(travel: 0.09), in: scenario)
    #expect(shows(scenario.slides.steps).last == 0.3)
    let revealed = scenario.slides.steps.compactMap {
      if case .reveal(let slide) = $0 { slide } else { nil }
    }
    #expect(
      revealed.first?.leavingMotion.endOffset
        == CGVector(dx: 0, dy: -FakeDisplays.main.visibleFrame.height))
    #expect(scenario.frame(of: 3) == scenario.rect(.full), "in its slot, under the panel")
    await swipe(.verticalMoved(travel: 0.2), .verticalEnded(velocity: 0), in: scenario)
    #expect(scenario.shown == [2])
    #expect(scenario.slides.steps.suffix(2) == [.settle(progress: 1), .lift])
  }

  @Test func oneAboveTheOtherWithoutPicturesItStepsAsTheFingersLift() async {
    let scenario = await scenario(config: Self.verticalPictures)
    scenario.slides.canCover = false
    await scenario.beginSwipe(.upward)
    await swipe(.verticalMoved(travel: 0.2), in: scenario)
    #expect(scenario.windowSystem.moves.isEmpty, "nothing follows the fingers")
    await scenario.endSwipe()
    #expect(scenario.shown == [2])
  }

  @Test func withWindowsNoPanelIsShown() async {
    let scenario = await scenario(config: Config())
    await swipe(.began, .moved(offset: -0.15), .ended(velocity: 0), in: scenario)
    #expect(scenario.slides.steps.isEmpty)
  }
}
