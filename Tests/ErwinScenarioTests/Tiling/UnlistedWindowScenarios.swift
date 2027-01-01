import CoreGraphics
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// A window its app doesn't list (a hidden tab taken for a window, a window on another Space)
/// gives up its slot and keeps its place, as a hidden app's windows do: whatever erwind guessed it
/// to be, no slot stays empty.
@Suite("Tiling: a window its app doesn't list")
@MainActor
struct UnlistedWindowScenarios {
  private let area = FakeDisplays.main.visibleFrame

  /// As `MacWindowSystem` reports a window its app stopped or started listing.
  private func setUnlisted(_ isUnlisted: Bool, _ id: UInt32, in scenario: Scenario) async {
    guard let index = scenario.windowSystem.windows.firstIndex(where: { $0.id.rawValue == id })
    else {
      Issue.record("no window \(id)")
      return
    }
    scenario.windowSystem.windows[index].isUnlisted = isUnlisted
    scenario.windowSystem.send(.updated(scenario.windowSystem.windows[index]))
    await scenario.runUntilQuiet()
  }

  @Test func anUnlistedWindowFreesItsSlotAndTheOthersTileAcrossIt() async {
    let scenario = await Scenario(workspaces: [1: [1, 2]])
    await setUnlisted(true, 2, in: scenario)
    #expect(scenario.list(1) == [1])
    #expect(scenario.frame(of: 1) == area)
    #expect(scenario.windowList.first { $0.id == WindowID(2) }?.isUnlisted == true)
  }

  @Test func aWindowListedAgainComesBackToItsPlace() async {
    let scenario = await Scenario(workspaces: [1: [1, 2, 3]])
    await setUnlisted(true, 1, in: scenario)
    #expect(scenario.list(1) == [2, 3])
    await setUnlisted(false, 1, in: scenario)
    #expect(scenario.list(1) == [1, 2, 3])
  }

  /// TextEdit stops listing a closing window, focuses its most recent one, and only then closes it.
  @Test(arguments: [LayoutKind.tall, .strip, .pages])
  func aWindowUnlistedBeforeItClosesHandsTheFocusOn(layout: LayoutKind) async {
    let scenario = await Scenario(workspaces: [1: [1, 2, 3]], layout: layout)
    await scenario.focus(1)
    await scenario.focus(2)
    await setUnlisted(true, 2, in: scenario)
    await scenario.focusThenClose(2, next: 1)
    #expect(scenario.focused == 3)
    #expect(scenario.windowSystem.focusCalls.last == WindowID(3))
    #expect(!scenario.isParked(3))
  }

  /// The user moved on, and the window closes later, or never: erwind focuses nothing.
  @Test(arguments: [false, true])
  func anUnlistedWindowLeftLongAgoLeavesTheFocus(closes: Bool) async {
    let scenario = await Scenario(workspaces: [1: [1, 2, 3]])
    await scenario.focus(2)
    await setUnlisted(true, 2, in: scenario)
    let focusCalls = scenario.windowSystem.focusCalls
    await scenario.focus(1)
    if closes { await scenario.close(2) }
    #expect(scenario.windowSystem.focusCalls == focusCalls)
  }

  /// A hidden tab reported as a window of its own (Ghostty restoring a group at launch).
  @Test func aNewWindowThatIsntListedTakesNoSlot() async {
    let scenario = await Scenario(workspaces: [1: [1]])
    var window = WindowInfo(id: WindowID(9), processID: 100, appName: "App", frame: area)
    window.isUnlisted = true
    scenario.windowSystem.windows.append(window)
    scenario.windowSystem.send(.created(window))
    await scenario.runUntilQuiet()
    #expect(scenario.list(1) == [1])
    #expect(scenario.frame(of: 1) == area)
  }
}
