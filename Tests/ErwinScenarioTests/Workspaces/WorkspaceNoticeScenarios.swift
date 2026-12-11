import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

@Suite("Workspaces: workspace notice")
@MainActor
struct WorkspaceNoticeScenarios {
  private static var noticeOn: Config {
    var config = Config()
    config.workspaces.showsNotice = true
    return config
  }

  @Test func switchingShowsTheWorkspaceNumber() async {
    let scenario = await Scenario(workspaces: [1: [1], 2: [2]], config: Self.noticeOn)

    await scenario.command("workspace focus 2")

    #expect(scenario.screenNotice.shown.map(\.text) == ["Workspace 2"])
    #expect(scenario.screenNotice.shown.map(\.area) == [FakeDisplays.main.visibleFrame])
  }

  @Test func theOnlyWindowFollowedToAnEmptyWorkspaceShowsIt() async {
    let scenario = await Scenario(workspaces: [1: [1]], config: Self.noticeOn)
    await scenario.focus(1)

    await scenario.command("window move-to-workspace 3 --follow")

    #expect(scenario.screenNotice.shown.map(\.text) == ["Workspace 3"])
  }

  @Test func showsOnTheDisplayThatBecomesFocused() async {
    let right = DisplayInfo(
      id: 2, frame: CGRect(x: 1800, y: 0, width: 1920, height: 1080),
      visibleFrame: CGRect(x: 1800, y: 30, width: 1920, height: 1050))
    let scenario = await Scenario(
      displays: [FakeDisplays.main, right], workspaces: [1: [1], 5: [2]], showing: [1, 5],
      config: Self.noticeOn)

    await scenario.command("workspace focus 5")

    #expect(scenario.screenNotice.shown.map(\.text) == ["Workspace 5"])
    #expect(scenario.screenNotice.shown.map(\.area) == [right.visibleFrame])
  }

  @Test func focusingTheWorkspaceOnScreenShowsNothing() async {
    let scenario = await Scenario(workspaces: [1: [1], 2: [2]], config: Self.noticeOn)

    await scenario.command("workspace focus 1")

    #expect(scenario.screenNotice.shown.isEmpty)
  }

  @Test func movingAWindowWithoutFollowingShowsNothing() async {
    let scenario = await Scenario(workspaces: [1: [1, 2]], config: Self.noticeOn)
    await scenario.focus(2)

    await scenario.command("window move-to-workspace 2")

    #expect(scenario.screenNotice.shown.isEmpty)
  }

  private static func twoDisplays() async -> Scenario {
    let scenario = await Scenario(
      displays: [FakeDisplays.main, FakeDisplays.secondary], workspaces: [1: [1, 2], 5: [3]],
      showing: [1, 5], config: noticeOn)
    await scenario.focus(1)
    return scenario
  }

  @Test(arguments: ["window move-to-workspace 5 --follow", "window move-to-display next --follow"])
  func followingAWindowToTheOtherDisplaysWorkspaceShowsIt(command: String) async {
    let scenario = await Self.twoDisplays()

    await scenario.command(command)

    #expect(scenario.screenNotice.shown.map(\.text) == ["Workspace 5"])
    #expect(scenario.screenNotice.shown.map(\.area) == [FakeDisplays.secondary.visibleFrame])
  }

  @Test func focusingAWindowOnTheOtherDisplayShowsItsWorkspace() async {
    let scenario = await Self.twoDisplays()

    await scenario.focus(3)

    #expect(scenario.screenNotice.shown.map(\.text) == ["Workspace 5"])
  }

  @Test func focusingAParkedWindowShowsItsWorkspace() async {
    let scenario = await Scenario(workspaces: [1: [1], 2: [2]], config: Self.noticeOn)

    await scenario.focus(2)
    await scenario.wait(.milliseconds(100))

    #expect(scenario.screenNotice.shown.map(\.text) == ["Workspace 2"])
  }

  @Test func movingTheWorkspaceToTheOtherDisplayShowsIt() async {
    let scenario = await Self.twoDisplays()

    await scenario.command("workspace move-to-display next")

    #expect(scenario.screenNotice.shown.map(\.text) == ["Workspace 1"])
  }

  @Test func theOverviewShowsNoNotice() async {
    let scenario = await Scenario.overview(config: Self.noticeOn)
    await scenario.command("overview show")

    await scenario.command("workspace focus 2")
    scenario.overview.send(.picked(1))
    await scenario.runUntilQuiet()

    #expect(scenario.shown == [1, 5])
    #expect(scenario.screenNotice.shown.isEmpty)
  }

  @Test func unpluggingTheFocusedDisplayShowsNothing() async {
    let scenario = await Self.twoDisplays()
    await scenario.focus(3)
    let before = scenario.screenNotice.shown.count

    await scenario.changeDisplays(to: [FakeDisplays.main])
    await scenario.wait(WindowManager.displaySettleDelay)

    #expect(scenario.screenNotice.shown.count == before)
  }

  @Test func offByDefault() async {
    let scenario = await Scenario(workspaces: [1: [1], 2: [2]])

    await scenario.command("workspace focus 2")

    #expect(scenario.screenNotice.shown.isEmpty)
  }
}
