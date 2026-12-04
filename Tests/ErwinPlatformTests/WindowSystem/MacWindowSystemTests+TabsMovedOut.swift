import ApplicationServices
import CoreGraphics
import ErwinCore
import ErwinServer
import ErwinTestSupport
import Testing

@testable import ErwinPlatform

/// Move Tab to New Window: the group keeps its slot, and the tab moved out is a window of its own.
@Suite("MacWindowSystem: a tab moved out")
@MainActor
struct MacWindowSystemTabsMovedOutTests {
  private let harness = WindowSystemHarness()
  private var accessibility: FakeAXClient { harness.accessibility }

  /// Windows 1 and 2, then a new tab, 3, shown in 1's place.
  private func withNewTab() async -> WindowSystemHarness {
    harness.addApp(100, windows: [1, 2])
    accessibility.focus(1, in: 100)
    await harness.start()
    accessibility.showTab(3, inPlaceOf: 1, tabs: 2)
    accessibility.post(kAXMainWindowChangedNotification, for: 3, in: 100)
    accessibility.post(kAXWindowCreatedNotification, for: 3, in: 100)
    _ = await harness.takeEvents()
    return harness
  }

  @Test func aTabMovedToAWindowOfItsOwnIsNew() async {
    let harness = await withNewTab()
    accessibility.setTabs(3, 1)
    accessibility.list(1)
    accessibility.post(kAXMainWindowChangedNotification, for: 3, in: 100)
    accessibility.post(kAXMovedNotification, for: 1, in: 100)
    accessibility.focus(1, in: 100)
    accessibility.post(kAXFocusedWindowChangedNotification, for: 1, in: 100)
    accessibility.post(kAXMainWindowChangedNotification, for: 1, in: 100)
    let events = await harness.takeEvents()
    #expect(events.created == [1])
    #expect(events.replaced.isEmpty)
    #expect(events.focused.last == 1)
  }

  /// The moved tab's move read before the group's change opens a burst: the group keeps the place
  /// erwind put it in, which no move of the app's changes (#151).
  @Test func aGroupKeepsItsPlaceWhenTheMovedTabsMoveIsReadFirst() async throws {
    let harness = await withNewTab()
    try harness.windowSystem.setFrame(WindowSystemHarness.frame(of: 1), of: WindowID(3))
    accessibility.change(3, frame: CGRect(x: 900, y: 80, width: 400, height: 300))
    accessibility.setTabs(3, 1)
    accessibility.post(kAXMovedNotification, for: 3, in: 100)
    _ = await harness.takeEvents()
    accessibility.list(1)
    accessibility.post(kAXMainWindowChangedNotification, for: 1, in: 100)
    let events = await harness.takeEvents()
    #expect(events.replaced == [TabTrace.Replacement(old: 3, new: 1)])
    #expect(events.created == [3])
  }
}
