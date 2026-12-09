import ErwinCore
import ErwinTestSupport
import Testing

/// `window move-to-workspace` there and back: the window comes back to the place it left from,
/// not after the window focused once it left. Workspace 1 holds windows 1, 2 and 3 in tall;
/// window 2 goes to workspace 2 and back, three times. Across displays, window 3 was focused last
/// on the workspace it comes back to.
@Suite("Workspaces: a window moved there and back keeps its place")
@MainActor
struct MoveBackToWorkspaceScenarios {
  @Test(arguments: ["", " --follow"])
  func onOneDisplay(follow: String) async {
    let scenario = await Scenario(workspaces: [1: [1, 2, 3], 2: [4]])
    for _ in 1...3 {
      await scenario.focus(2)
      await scenario.command("window move-to-workspace 2\(follow)")
      if follow.isEmpty { await scenario.command("workspace focus 2") }
      await scenario.focus(2)
      await scenario.command("window move-to-workspace 1 --follow")
    }
    #expect(scenario.list(1) == [1, 2, 3])
    #expect(scenario.list(2) == [4])
  }

  @Test func acrossDisplays() async {
    let scenario = await Scenario(
      displays: [FakeDisplays.main, FakeDisplays.right], workspaces: [4: [1, 2, 3], 5: [11]],
      showing: [4, 5])
    for _ in 1...3 {
      await scenario.focus(2)
      await scenario.command("window move-to-workspace 5")
      await scenario.focus(3)
      await scenario.focus(2)
      await scenario.command("window move-to-workspace 4")
    }
    #expect(scenario.list(4) == [1, 2, 3])
    #expect(scenario.list(5) == [11])
  }

  @Test func aClosedWindowsIdUsedAgainDoesntInheritItsPlace() async {
    let scenario = await Scenario(workspaces: [1: [1, 2, 3], 2: [4]])
    await scenario.focus(2)
    await scenario.command("window move-to-workspace 2 --follow")
    await scenario.close(2)
    await scenario.open(makeWindow(id: 2))
    await scenario.focus(2)
    await scenario.command("window move-to-workspace 1 --follow")
    #expect(scenario.list(1) == [1, 3, 2], "in after the focused window, as a new one")
  }
}
