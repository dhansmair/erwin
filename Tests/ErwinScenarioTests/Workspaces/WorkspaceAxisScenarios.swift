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

  @Test func aWindowSentToAnotherWorkspaceJumpsOutOnTheVerticalAxis() async {
    let scenario = await scenario(axis: .vertical)
    await scenario.focus(2)
    scenario.windowSystem.clearRecordedCalls()
    await scenario.start("window move-to-workspace next")
    await scenario.runUntilQuiet()
    #expect(!scenario.windowSystem.nudges.contains { $0.id == WindowID(2) }, "it doesn't slide")
    #expect(scenario.isParked(2))
  }

  @Test func aWindowSentToAnotherWorkspaceSlidesOutSideBySide() async {
    let scenario = await scenario(axis: .horizontal)
    await scenario.focus(2)
    scenario.windowSystem.clearRecordedCalls()
    await scenario.start("window move-to-workspace next")
    await scenario.runUntilQuiet()
    #expect(scenario.windowSystem.nudges.contains { $0.id == WindowID(2) })
    #expect(scenario.isParked(2))
  }

  @Test func workspacesSideBySideStillSlide() async {
    let scenario = await scenario(axis: .horizontal)
    scenario.windowSystem.clearRecordedCalls()
    await scenario.start("workspace focus next")
    await scenario.runUntilQuiet()
    #expect(!scenario.windowSystem.nudges.isEmpty)
  }

  @Test(arguments: [("next", -1.0), ("prev", 1.0)])
  func picturesSlideUpOrDownWhileTheWindowsJump(command: String, direction: Double) async throws {
    var config = Config()
    config.slides.mode = .pictures
    config.workspaces.axis = .vertical
    let scenario = await Scenario(workspaces: [1: [1, 2], 2: [3], 4: [4]], config: config)
    scenario.windowSystem.clearRecordedCalls()
    await scenario.command("workspace focus \(command)")
    let slide = try #require(scenario.slides.covered.first)
    let height = FakeDisplays.main.visibleFrame.height
    #expect(slide.leavingMotion.endOffset == CGVector(dx: 0, dy: direction * height))
    #expect(slide.enteringMotion.startOffset == CGVector(dx: 0, dy: -direction * height))
  }
}
