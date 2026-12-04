import ApplicationServices
import CoreGraphics
import ErwinCore
import ErwinServer
import ErwinTestSupport
import Testing

@testable import ErwinPlatform

/// Each settle marks the windows the app lists and those it doesn't, whatever the tab groups
/// made of the read.
@Suite("MacWindowSystem: windows the app doesn't list")
@MainActor
struct MacWindowSystemUnlistedTests {
  private let harness = WindowSystemHarness()
  private var accessibility: FakeAXClient { harness.accessibility }

  private func started(windows: [UInt32] = [1, 2]) async -> WindowSystemHarness {
    harness.addApp(100, windows: windows)
    accessibility.focus(1, in: 100)
    await harness.start()
    _ = await harness.takeEvents()
    return harness
  }

  private func unlisted(_ harness: WindowSystemHarness) -> [UInt32] {
    harness.windowSystem.snapshot().filter(\.isUnlisted).map(\.id.rawValue)
  }

  /// As a window on another Space, or a hidden tab erwind took for one.
  @Test func aWindowThatLeavesTheListIsMarkedAndBackAgainUnmarked() async {
    let harness = await started()
    accessibility.unlist(2)
    accessibility.post(kAXFocusedWindowChangedNotification, for: 1, in: 100)
    let left = await harness.takeEvents()
    #expect(left.updated.filter(\.isUnlisted).map(\.id.rawValue) == [2])
    #expect(unlisted(harness) == [2])
    accessibility.list(2)
    accessibility.post(kAXFocusedWindowChangedNotification, for: 1, in: 100)
    let back = await harness.takeEvents()
    #expect(back.updated.map(\.id.rawValue) == [2])
    #expect(unlisted(harness).isEmpty)
  }

  /// Window 1 went to another Space, then 2 closed: back on 1's Space, a focus on it alone is
  /// enough to read the app's windows again, or 1 would stay without a slot.
  @Test func aWindowBackFromAnotherSpaceIsUnmarkedAtItsFocusAlone() async {
    let harness = await started()
    accessibility.unlist(1)
    accessibility.post(kAXFocusedWindowChangedNotification, for: 2, in: 100)
    _ = await harness.takeEvents()
    accessibility.removeWindow(2)
    accessibility.post(kAXUIElementDestroyedNotification, for: 2, in: 100)
    _ = await harness.takeEvents()
    #expect(unlisted(harness) == [1])
    accessibility.list(1)
    accessibility.post(kAXFocusedWindowChangedNotification, for: 1, in: 100)
    _ = await harness.takeEvents()
    #expect(unlisted(harness).isEmpty)
  }

  /// Leaving full screen in TextEdit sends only a transient window's creation and close.
  @Test func aWindowBackFromFullScreenIsUnmarkedAtAWindowCreated() async {
    let harness = await started()
    accessibility.unlist(1)
    accessibility.post(kAXFocusedWindowChangedNotification, for: 2, in: 100)
    _ = await harness.takeEvents()
    accessibility.list(1)
    accessibility.addWindow(id: 5, frame: WindowSystemHarness.frame(of: 5), in: 100)
    accessibility.post(kAXWindowCreatedNotification, for: 5, in: 100)
    _ = await harness.takeEvents()
    #expect(unlisted(harness).isEmpty)
  }

  /// A tab opened in the background (Finder's Open in New Tab) is never listed, nor main or
  /// focused: it doesn't hold its burst for the reads tried again.
  @Test func aTabOpenedInTheBackgroundIsReportedUnlistedAtOnce() async {
    harness.addApp(100, windows: [1, 2])
    accessibility.setTabs(1, 2)
    accessibility.focus(1, in: 100)
    await harness.start()
    _ = await harness.takeEvents()
    accessibility.addWindow(id: 5, frame: WindowSystemHarness.frame(of: 1), in: 100)
    accessibility.unlist(5)
    accessibility.post(kAXWindowCreatedNotification, for: 5, in: 100)
    #expect(await harness.takeEvents().created == [5])
    #expect(unlisted(harness) == [5])
  }

  /// Ghostty restores a group at launch and reports its hidden tab as focused. The app may list it
  /// a moment later, so it is read again first.
  @Test func aHiddenTabFirstSeenAsFocusedIsUnlisted() async {
    harness.addApp(100, windows: [1, 2])
    accessibility.unlist(2)
    accessibility.setTabs(1, 2)
    accessibility.focus(2, in: 100)
    await harness.start()
    _ = await harness.takeEvents()
    accessibility.post(kAXFocusedWindowChangedNotification, for: 2, in: 100)
    var events = await harness.takeEvents()
    #expect(events.created.isEmpty, "the read is tried again")
    for _ in 0..<AppTabs.readAttempts {
      harness.clock.advance(by: AppTabs.readRetryDelay)
      events += await harness.takeEvents()
    }
    #expect(events.created == [2])
    #expect(unlisted(harness) == [2])
  }

  /// More likely a short read of an app busy with a new tab than the whole app gone away.
  @Test func aReadListingNothingMarksNothing() async {
    let harness = await started()
    accessibility.unlist(1)
    accessibility.unlist(2)
    accessibility.post(kAXFocusedWindowChangedNotification, for: 1, in: 100)
    _ = await harness.takeEvents()
    #expect(unlisted(harness).isEmpty)
  }
}
