import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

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

  @Test func offByDefault() async {
    let scenario = await Scenario(workspaces: [1: [1], 2: [2]])

    await scenario.command("workspace focus 2")

    #expect(scenario.screenNotice.shown.isEmpty)
  }
}
