import ApplicationServices
import CoreGraphics
import ErwinCore
import ErwinServer
import ErwinTestSupport
import Testing

@testable import ErwinPlatform

/// Native tab groups, in the sequences measured in `macos-behaviour.md` (Native tabs): one window
/// per group is reported, the tab shown.
@Suite("MacWindowSystem: tab groups")
@MainActor
struct MacWindowSystemTabsTests {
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

  /// Window 1 with a new tab, 3, shown in its place.
  private func withNewTab() async -> WindowSystemHarness {
    let harness = await started()
    accessibility.showTab(3, inPlaceOf: 1, tabs: 2)
    accessibility.post(kAXMainWindowChangedNotification, for: 3, in: 100)
    accessibility.post(kAXWindowCreatedNotification, for: 3, in: 100)
    _ = await harness.takeEvents()
    return harness
  }

  private func reported(_ harness: WindowSystemHarness) -> [UInt32] {
    harness.windowSystem.snapshot().map(\.id.rawValue)
  }

  @Test func aNewTabTakesTheShownTabsPlace() async {
    let harness = await started()
    accessibility.showTab(3, inPlaceOf: 1, tabs: 2)
    accessibility.post(kAXMainWindowChangedNotification, for: 3, in: 100)
    accessibility.post(kAXWindowCreatedNotification, for: 3, in: 100)
    let events = await harness.takeEvents()
    #expect(events.replaced == [Replacement(old: 1, new: 3)])
    #expect(events.created.isEmpty)
    #expect(reported(harness) == [2, 3])
  }

  @Test func aNewTabWhoseFocusComesFirstTakesTheShownTabsPlaceAsInFinder() async {
    let harness = await started()
    accessibility.showTab(3, inPlaceOf: 1, tabs: 2)
    accessibility.post(kAXFocusedWindowChangedNotification, for: 3, in: 100)
    accessibility.post(kAXMainWindowChangedNotification, for: 3, in: 100)
    accessibility.post(kAXWindowCreatedNotification, for: 3, in: 100)
    let events = await harness.takeEvents()
    #expect(events.replaced == [Replacement(old: 1, new: 3)])
    #expect(events.created.isEmpty)
    #expect(events.focused.last == 3, "the focus waits until the tab is known")
    #expect(reported(harness) == [2, 3])
  }

  @Test func selectingAHiddenTabShowsItInThePlaceOfTheOther() async {
    let harness = await withNewTab()
    accessibility.showTab(1, inPlaceOf: 3, tabs: 2)
    accessibility.post(kAXMainWindowChangedNotification, for: 1, in: 100)
    #expect(await harness.takeEvents().replaced == [Replacement(old: 3, new: 1)])
    #expect(reported(harness) == [1, 2])
  }

  @Test func closingTheShownTabShowsTheNextInItsPlaceWithoutAClose() async {
    let harness = await withNewTab()
    accessibility.showTab(1, inPlaceOf: 3, tabs: 1)
    accessibility.removeWindow(3)
    accessibility.post(kAXMainWindowChangedNotification, for: 1, in: 100)
    accessibility.post(kAXUIElementDestroyedNotification, for: 3, in: 100)
    let events = await harness.takeEvents()
    #expect(events.replaced == [Replacement(old: 3, new: 1)])
    #expect(events.destroyed.isEmpty)
  }

  @Test func aHiddenTabClosingIsNotReported() async {
    let harness = await withNewTab()
    accessibility.removeWindow(1)
    accessibility.post(kAXUIElementDestroyedNotification, for: 1, in: 100)
    #expect(await harness.takeEvents().isEmpty)
  }

  @Test func aHiddenTabsMovesAreNotReported() async {
    let harness = await withNewTab()
    accessibility.change(1, frame: CGRect(x: 900, y: 80, width: 400, height: 300))
    accessibility.post(kAXMovedNotification, for: 1, in: 100)
    #expect(await harness.takeEvents().isEmpty)
  }

  @Test func nothingIsWrittenToAHiddenTab() async {
    let harness = await withNewTab()
    accessibility.forgetCalls()
    #expect(throws: WindowSystemError.windowGone(WindowID(1))) {
      try harness.windowSystem.setFrame(CGRect(x: 0, y: 0, width: 10, height: 10), of: WindowID(1))
    }
    #expect(accessibility.calls(on: 1).isEmpty)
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

  @Test func aTabGroupOpenBeforeErwindStartedKeepsItsSlot() async {
    harness.addApp(100, windows: [1, 2])
    accessibility.addWindow(id: 5, frame: WindowSystemHarness.frame(of: 5), in: 100)
    accessibility.unlist(5)
    accessibility.setTabs(1, 2)
    accessibility.focus(1, in: 100)
    await harness.start()
    _ = await harness.takeEvents()
    accessibility.showTab(5, inPlaceOf: 1, tabs: 2)
    accessibility.post(kAXMainWindowChangedNotification, for: 5, in: 100)
    let events = await harness.takeEvents()
    #expect(events.replaced == [Replacement(old: 1, new: 5)])
    #expect(events.created.isEmpty)
    #expect(reported(harness) == [2, 5])
  }

  @Test func aWindowClosingAsItsAppQuitsIsReportedGone() async {
    let harness = await started()
    accessibility.post(kAXFocusedWindowChangedNotification, for: 1, in: 100)
    accessibility.removeWindow(2)
    accessibility.post(kAXUIElementDestroyedNotification, for: 2, in: 100)
    harness.workspace.quit(100)
    #expect(await harness.takeEvents().destroyed.sorted() == [1, 2])
  }

  @Test func theFocusOfAHiddenTabIsntReportedAsItsAppComesToTheFront() async {
    let harness = await withNewTab()
    accessibility.focus(1, in: 100)
    harness.workspace.activate(100)
    #expect(!(await harness.takeEvents().focused.contains(1)))
  }

  @Test func anAppRefusingMainWindowChangesIsStillObserved() async {
    accessibility.refuse(kAXMainWindowChangedNotification)
    let harness = await started()
    #expect(reported(harness) == [1, 2])
    accessibility.addWindow(id: 3, frame: WindowSystemHarness.frame(of: 3), in: 100)
    accessibility.post(kAXWindowCreatedNotification, for: 3, in: 100)
    #expect(await harness.takeEvents().created == [3])
  }

  @Test func aFocusReportedAtOnceIsntFollowedByAnOlderOneThatWaited() async {
    let harness = await started()
    accessibility.addWindow(id: 3, frame: WindowSystemHarness.frame(of: 3), in: 100)
    accessibility.post(kAXFocusedWindowChangedNotification, for: 3, in: 100)
    accessibility.post(kAXFocusedWindowChangedNotification, for: 2, in: 100)
    let events = await harness.takeEvents()
    #expect(events.created == [3])
    #expect(events.focused.last == 2)
  }

  @Test func aTabShownThatCantBeReadIsReportedOnceItCan() async {
    let harness = await withNewTab()
    accessibility.failReads(of: 1, true)
    accessibility.showTab(1, inPlaceOf: 3, tabs: 2)
    accessibility.post(kAXMainWindowChangedNotification, for: 1, in: 100)
    let first = await harness.takeEvents()
    #expect(first.tabbed == [3], "the tab hidden leaves its slot all the same")
    accessibility.failReads(of: 1, false)
    accessibility.post(kAXFocusedWindowChangedNotification, for: 2, in: 100)
    #expect(await harness.takeEvents().created == [1])
  }

  @Test func aWindowFirstSeenThatCantBeReadIsReportedOnceItCan() async {
    let harness = await started()
    accessibility.addWindow(id: 3, frame: WindowSystemHarness.frame(of: 3), in: 100)
    accessibility.failReads(of: 3, true)
    accessibility.post(kAXFocusedWindowChangedNotification, for: 3, in: 100)
    #expect(await harness.takeEvents().created.isEmpty)
    accessibility.failReads(of: 3, false)
    accessibility.post(kAXFocusedWindowChangedNotification, for: 2, in: 100)
    #expect(await harness.takeEvents().created == [3])
  }

  @Test func aTabSelectedInAWindowThatWasntMainTakesItsPlace() async {
    let harness = await started()
    accessibility.showTab(3, inPlaceOf: 2, tabs: 2)
    accessibility.post(kAXMainWindowChangedNotification, for: 3, in: 100)
    accessibility.post(kAXWindowCreatedNotification, for: 3, in: 100)
    let events = await harness.takeEvents()
    #expect(events.replaced == [Replacement(old: 2, new: 3)])
    #expect(events.created.isEmpty)
    #expect(reported(harness) == [1, 3])
  }

  @Test func aTabClickedInAWindowThatWasntMainTakesTheFocusWithoutAFocusChange() async {
    let harness = await started()
    harness.workspace.activate(100)
    _ = await harness.takeEvents()
    accessibility.showTab(3, inPlaceOf: 2, tabs: 2)
    accessibility.focus(3, in: 100)
    accessibility.post(kAXMainWindowChangedNotification, for: 3, in: 100)
    let events = await harness.takeEvents()
    #expect(events.replaced == [Replacement(old: 2, new: 3)])
    #expect(events.focused.last == 3)
  }

  @Test func theShownTabOfAWindowNotInFrontClosingShowsTheNextInItsPlace() async {
    let harness = await withNewTab()
    accessibility.showTab(1, inPlaceOf: 3, tabs: 1)
    accessibility.removeWindow(3)
    accessibility.post(kAXUIElementDestroyedNotification, for: 3, in: 100)
    let events = await harness.takeEvents()
    #expect(events.replaced == [Replacement(old: 3, new: 1)])
    #expect(events.destroyed.isEmpty)
  }

  @Test func aNewTabIsntReportedUpdatedBeforeItsBurstSettles() async {
    let harness = await started()
    accessibility.post(kAXMovedNotification, for: 2, in: 100)
    accessibility.showTab(3, inPlaceOf: 1, tabs: 2)
    accessibility.post(kAXMainWindowChangedNotification, for: 3, in: 100)
    accessibility.post(kAXTitleChangedNotification, for: 3, in: 100)
    let events = await harness.takeEvents()
    #expect(!events.updated.contains { $0.id == WindowID(3) })
    #expect(events.replaced == [Replacement(old: 1, new: 3)])
  }

  @Test func aWindowMergedIntoAnothersGroupIsTabbed() async {
    let harness = await started()
    accessibility.unlist(2)
    accessibility.setTabs(1, 2)
    accessibility.post(kAXFocusedWindowChangedNotification, for: 1, in: 100)
    #expect(await harness.takeEvents().tabbed == [2])
    #expect(reported(harness) == [1])
  }

  @Test func aWindowOnAnotherSpaceIsLeftAlone() async {
    let harness = await started()
    accessibility.unlist(2)
    accessibility.post(kAXFocusedWindowChangedNotification, for: 1, in: 100)
    let events = await harness.takeEvents()
    #expect(events.tabbed.isEmpty && events.destroyed.isEmpty)
    #expect(reported(harness) == [1, 2])
  }

  @Test func aWindowOnTheSpaceSwitchedToReplacesNothing() async {
    harness.addApp(100, windows: [1, 2])
    accessibility.unlist(2)
    accessibility.focus(1, in: 100)
    await harness.start()
    _ = await harness.takeEvents()
    accessibility.unlist(1)
    accessibility.list(2)
    accessibility.setTabs(2, 2)
    accessibility.focus(2, in: 100)
    accessibility.post(kAXMainWindowChangedNotification, for: 2, in: 100)
    let events = await harness.takeEvents()
    #expect(events.replaced.isEmpty)
    #expect(events.created == [2])
    #expect(reported(harness) == [1, 2])
  }

  @Test func aReportedWindowBecomingMainReplacesNothing() async {
    let harness = await started()
    accessibility.setTabs(2, 3)
    accessibility.unlist(1)
    accessibility.post(kAXMainWindowChangedNotification, for: 2, in: 100)
    #expect(await harness.takeEvents().replaced.isEmpty)
  }
}

/// Who took whose place.
private struct Replacement: Equatable {
  let old: UInt32
  let new: UInt32
}

extension [WindowEvent] {
  fileprivate var replaced: [Replacement] {
    compactMap { event in
      guard case .replaced(let old, let new) = event else { return nil }
      return Replacement(old: old.rawValue, new: new.id.rawValue)
    }
  }

  fileprivate var tabbed: [UInt32] {
    compactMap { if case .tabbed(let id) = $0 { id.rawValue } else { nil } }
  }
}
