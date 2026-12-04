import ApplicationServices
import CoreGraphics
import ErwinCore
import ErwinServer
import ErwinTestSupport
import Testing

@testable import ErwinPlatform

/// A read of an app's windows that fails while a tab burst waits: a failed read isn't an app
/// without windows (Finder busy with a new tab, macOS 27.2).
@Suite("MacWindowSystem: tab reads that fail")
@MainActor
struct MacWindowSystemTabReadsTests {
  private let harness = WindowSystemHarness()
  private var accessibility: FakeAXClient { harness.accessibility }

  /// Windows 1 and 2, with 1 the main window.
  private func started() async -> WindowSystemHarness {
    harness.addApp(100, windows: [1, 2])
    accessibility.focus(1, in: 100)
    await harness.start()
    _ = await harness.takeEvents()
    return harness
  }

  @Test func aNewTabWaitsForAReadThatWorksToTakeTheShownTabsPlace() async {
    let harness = await started()
    accessibility.failWindowList(of: 100, true)
    accessibility.showTab(3, inPlaceOf: 1, tabs: 2)
    accessibility.post(kAXMainWindowChangedNotification, for: 3, in: 100)
    accessibility.post(kAXWindowCreatedNotification, for: 3, in: 100)
    #expect(await harness.takeEvents().created.isEmpty, "nothing is concluded from a failed read")
    accessibility.failWindowList(of: 100, false)
    harness.clock.advance(by: AppTabs.readRetryDelay)
    let events = await harness.takeEvents()
    #expect(events.created.isEmpty)
    #expect(harness.windowSystem.snapshot().map(\.id.rawValue).sorted() == [2, 3])
  }

  /// Without a tab group, a window created is no tab, and its app's windows aren't read.
  @Test func aNewWindowInAnAppWithoutTabGroupsIsReportedAtOnce() async {
    let harness = await started()
    accessibility.failWindowList(of: 100, true)
    accessibility.addWindow(id: 4, frame: WindowSystemHarness.frame(of: 4), in: 100)
    accessibility.post(kAXWindowCreatedNotification, for: 4, in: 100)
    #expect(await harness.takeEvents().created == [4])
  }

  /// In an app with a tab group, a window created may be a new tab, created before it is main.
  @Test func aNewWindowIsReportedOnceTheReadsAreGivenUp() async {
    harness.addApp(100, windows: [1, 2])
    accessibility.setTabs(2, 2)
    await harness.start()
    _ = await harness.takeEvents()
    accessibility.failWindowList(of: 100, true)
    accessibility.addWindow(id: 4, frame: WindowSystemHarness.frame(of: 4), in: 100)
    accessibility.post(kAXWindowCreatedNotification, for: 4, in: 100)
    var created: [UInt32] = await harness.takeEvents().created
    for _ in 0..<10 where created.isEmpty {
      harness.clock.advance(by: AppTabs.readRetryDelay)
      created = await harness.takeEvents().created
    }
    #expect(created == [4])
  }

  /// Ghostty sends only a main window change for a tab clicked in a window that wasn't main: the
  /// focus is read even when the burst is given up.
  @Test func aBurstGivenUpReportsTheFocusAfterAMainWindowChange() async {
    let harness = await started()
    harness.workspace.activate(100)
    _ = await harness.takeEvents()
    accessibility.failWindowList(of: 100, true)
    accessibility.focus(2, in: 100)
    accessibility.post(kAXMainWindowChangedNotification, for: 2, in: 100)
    var events = await harness.takeEvents()
    for _ in 0..<10 {
      harness.clock.advance(by: AppTabs.readRetryDelay)
      events += await harness.takeEvents()
    }
    #expect(events.focused.last == 2)
  }
}
