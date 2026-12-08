import CoreGraphics
import ErwinCore
import ErwinTestSupport
import Testing

/// `window move-to-workspace` to a workspace on the other display, with the displays side by
/// side: the windows left behind retile into the space the window left (#242). Display 1 shows
/// workspace 4 with windows 1, 2 and 3 in tall; display 2 shows workspace 5 with window 11.
@Suite("Several displays: erwin window move-to-workspace onto another display")
@MainActor
struct MoveToWorkspaceOnAnotherDisplayScenarios {
  @Test(arguments: [
    "5", "5 --follow", "6", "6 --follow", "next --within all", "next --within all --follow",
  ])
  func theWindowsLeftBehindRetile(command: String) async {
    let scenario = await Scenario(
      displays: [FakeDisplays.main, FakeDisplays.right], workspaces: [4: [1, 2, 3], 5: [11]],
      showing: [4, 5], animates: true)
    await scenario.focus(2)

    await scenario.command("window move-to-workspace \(command)")

    #expect(scenario.list(4) == [1, 3])
    #expect(scenario.frame(of: 1) == scenario.rect(.leftHalf))
    #expect(scenario.frame(of: 3) == scenario.rect(.rightHalf), "no gap where window 2 was")
  }
}
