import ErwinCore
import ErwinTestSupport
import Testing

@Suite("The stack layouts")
@MainActor
struct StackScenarios {
  @Test func hstackPutsTheWindowsSideBySide() async {
    let scenario = await Scenario(workspaces: [1: [1, 2]], layout: .hstack)
    #expect(scenario.frame(of: 1) == scenario.rect(.leftHalf))
    #expect(scenario.frame(of: 2) == scenario.rect(.rightHalf))
  }

  @Test func vstackPutsTheWindowsAboveEachOther() async {
    let scenario = await Scenario(workspaces: [1: [1, 2]])
    await scenario.command("layout set vstack")
    #expect(scenario.frame(of: 1) == scenario.rect(.top))
    #expect(scenario.frame(of: 2) == scenario.rect(.bottom))
  }

  @Test(arguments: [LayoutKind.hstack, .vstack])
  func aStackHasNoRatio(kind: LayoutKind) async {
    let scenario = await Scenario(workspaces: [1: [1, 2, 3]], layout: kind)
    scenario.windowSystem.clearRecordedCalls()
    #expect(
      await scenario.command("layout ratio +0.1")
        == .message("\(kind.rawValue) has no master ratio"))
    #expect(scenario.windowSystem.moves.isEmpty)
  }
}
