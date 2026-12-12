import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

@Suite("Workspaces: axis")
@MainActor
struct WorkspaceAxisScenarios {
  private func scenario(axis: WorkspaceAxis) async -> Scenario {
    var config = Config()
    config.workspaces.axis = axis
    return await Scenario(
      workspaces: [1: [1, 2]], config: config, animates: true, slide: .milliseconds(48),
      frameInterval: .milliseconds(16))
  }

  @Test func workspacesOneAboveTheOtherSwitchWithoutASlide() async {
    let scenario = await scenario(axis: .vertical)
    scenario.windowSystem.clearRecordedCalls()
    await scenario.command("workspace focus next")
    #expect(scenario.windowSystem.nudges.isEmpty, "nothing slides")
    #expect(scenario.isParked(1))
    #expect(scenario.isParked(2))

    await scenario.command("workspace focus prev")
    #expect(scenario.windowSystem.nudges.isEmpty, "nothing slides back either")
    #expect(scenario.frame(of: 1) == scenario.rect(.leftHalf))
    #expect(scenario.frame(of: 2) == scenario.rect(.rightHalf))
  }

  @Test func workspacesSideBySideStillSlide() async {
    let scenario = await scenario(axis: .horizontal)
    scenario.windowSystem.clearRecordedCalls()
    await scenario.start("workspace focus next")
    await scenario.runUntilQuiet()
    #expect(!scenario.windowSystem.nudges.isEmpty)
  }
}
