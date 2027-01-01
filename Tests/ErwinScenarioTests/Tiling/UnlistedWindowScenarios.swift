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

  /// TextEdit focuses its most recent window, stops listing the closing one, and then closes it, all
  /// within a few frames.
  @Test(arguments: [LayoutKind.tall, .strip, .pages], [false, true])
  func aWindowUnlistedBeforeItClosesHandsTheFocusOn(
    layout: LayoutKind, isUnlistedFirst: Bool
  ) async throws {
    let scenario = await Scenario(workspaces: [1: [1, 2, 3]], layout: layout)
    await scenario.focus(1)
    await scenario.focus(2)
    var closing = try #require(scenario.windowList.first { $0.id == WindowID(2) })
    closing.isUnlisted = true
    let events: [WindowEvent] = [.focused(WindowID(1)), .updated(closing)]
    for event in isUnlistedFirst ? events.reversed() : events {
      scenario.windowSystem.send(event)
    }
    await scenario.harness.settle()
    await scenario.close(2)
    #expect(scenario.focused == 3)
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
