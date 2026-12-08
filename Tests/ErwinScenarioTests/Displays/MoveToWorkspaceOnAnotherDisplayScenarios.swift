import CoreGraphics
import ErwinCore
import ErwinTestSupport
import Testing

/// `window move-to-workspace` to a workspace on the other display, with the displays side by
/// side: the windows left behind retile into the space the window left (#242). Display 1 shows
/// workspace 4 with windows 1, 2 and 3 in tall; display 2 shows workspace 5 or 6, and window 2 is
/// sent to the one shown there or to the parked one.
@Suite("Several displays: erwin window move-to-workspace onto another display")
@MainActor
struct MoveToWorkspaceOnAnotherDisplayScenarios {
  /// `next --within all` from workspace 4 is workspace 5.
  nonisolated static let targets = ["5", "6", "next --within all"]

  private func sending(_ target: String, follow: Bool, displayTwoShows shown: Int) async
    -> Scenario
  {
    let scenario = await Scenario(
      displays: [FakeDisplays.main, FakeDisplays.right], workspaces: [4: [1, 2, 3], 5: [11]],
      showing: [4, shown], animates: true)
    await scenario.focus(2)
    await scenario.command("window move-to-workspace \(target)\(follow ? " --follow" : "")")
    return scenario
  }

  private func number(of target: String) -> Int { Int(target) ?? 5 }

  @Test(arguments: targets, [5, 6])
  func theWindowsLeftBehindRetile(target: String, displayTwoShows shown: Int) async {
    for follow in [false, true] {
      let scenario = await sending(target, follow: follow, displayTwoShows: shown)

      #expect(scenario.list(4) == [1, 3], "follow: \(follow)")
      #expect(scenario.frame(of: 1) == scenario.rect(.leftHalf), "follow: \(follow)")
      #expect(scenario.frame(of: 3) == scenario.rect(.rightHalf), "no gap, follow: \(follow)")
      #expect(scenario.workspaces[2] == number(of: target), "follow: \(follow)")
    }
  }

  @Test(arguments: targets, [5, 6])
  func withFollowDisplayTwoShowsTheWindow(target: String, displayTwoShows shown: Int) async {
    let scenario = await sending(target, follow: true, displayTwoShows: shown)

    #expect(scenario.focusedDisplay == 2)
    #expect(scenario.focused == 2)
    #expect(!scenario.isParked(2))
    #expect(scenario.rect(.full, display: 2).contains(scenario.frame(of: 2) ?? .zero))
  }

  @Test(arguments: targets, [5, 6])
  func withoutFollowAWindowSentToAParkedWorkspaceParks(
    target: String, displayTwoShows shown: Int
  ) async {
    let scenario = await sending(target, follow: false, displayTwoShows: shown)

    #expect(scenario.isParked(2) == (number(of: target) != shown))
  }
}
