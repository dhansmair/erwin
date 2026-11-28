import CoreGraphics
import Testing
import TylerCore

@testable import TylerPlatform

/// The sequences of `macos-behaviour.md` (Native tabs), as `AppConnection` hands them over.
@Suite("TabGroups")
struct TabGroupsTests {
  /// Window 1 with a second tab, 2, shown: 1 is hidden.
  private func twoTabs() -> TabGroups {
    var tabs = TabGroups(listing: tabListing([1: 1]), main: WindowID(1))
    tabs.mainChanged(to: WindowID(2))
    _ = tabs.holds(firstSeen: WindowID(2))
    _ = tabs.settle(tabListing([2: 2]), tracked: trackedTabs(1, 2))
    return tabs
  }

  @Test func aNewTabTakesTheShownTabsPlace() {
    var tabs = TabGroups(listing: tabListing([1: 1]), main: WindowID(1))
    let opened = tabs.open()
    tabs.mainChanged(to: WindowID(2))
    _ = tabs.holds(firstSeen: WindowID(2))
    let held = tabs.holds(created: WindowID(2))
    let changes = tabs.settle(tabListing([2: 2]), tracked: trackedTabs(1, 2))
    #expect(opened && held)
    #expect(changes == [tabReplaced(1, with: 2)])
    #expect(tabs.hidden == [WindowID(1)])
  }

  @Test func aTabOfAGroupOpenSinceBeforeStartTakesTheShownTabsPlace() {
    var tabs = TabGroups(listing: tabListing([1: 3]), main: WindowID(1))
    tabs.mainChanged(to: WindowID(5))
    _ = tabs.holds(firstSeen: WindowID(5))
    let changes = tabs.settle(tabListing([5: 3]), tracked: trackedTabs(1, 5))
    #expect(changes == [tabReplaced(1, with: 5)])
    #expect(tabs.hidden == [WindowID(1)])
  }

  @Test func selectingAHiddenTabSwapsTheTwo() {
    var tabs = twoTabs()
    tabs.mainChanged(to: WindowID(1))
    let changes = tabs.settle(tabListing([1: 2]), tracked: trackedTabs(1, 2))
    #expect(changes == [tabReplaced(2, with: 1)])
    #expect(tabs.hidden == [WindowID(2)])
  }

  @Test func closingTheShownTabShowsTheNextInItsPlace() {
    var tabs = twoTabs()
    tabs.mainChanged(to: WindowID(1))
    let held = tabs.holds(destroyed: WindowID(2), frame: TabFrames.frame)
    let changes = tabs.settle(tabListing([1: 1]), tracked: trackedTabs(1))
    #expect(held)
    #expect(changes == [tabReplaced(2, with: 1)])
    #expect(tabs.hidden.isEmpty)
  }

  @Test func aHiddenTabClosingIsNeverReported() {
    var tabs = twoTabs()
    let held = tabs.holds(destroyed: WindowID(1), frame: TabFrames.frame)
    #expect(held)
    #expect(tabs.hidden.isEmpty)
  }

  @Test func aTabMovedToANewWindowIsNew() {
    var tabs = twoTabs()
    tabs.mainChanged(to: WindowID(1))
    let changes = tabs.settle(tabListing([1: 1, 2: 1]), tracked: trackedTabs(1, 2))
    #expect(changes == [.created(WindowID(1))])
    #expect(tabs.hidden.isEmpty)
  }

  @Test func aWindowAlreadyReportedNeverTakesOverAsOnASpaceSwitch() {
    var tabs = TabGroups(listing: tabListing([1: 2]), main: WindowID(1))
    tabs.mainChanged(to: WindowID(5))
    let changes = tabs.settle(tabListing([5: 2]), tracked: trackedTabs(1, 5))
    #expect(changes.isEmpty)
    #expect(tabs.hidden.isEmpty)
  }

  @Test func aWindowClosingAsAnotherBecomesMainIsDestroyed() {
    var tabs = TabGroups(listing: tabListing([1: 1, 2: 1]), main: WindowID(1))
    tabs.mainChanged(to: WindowID(2))
    let held = tabs.holds(destroyed: WindowID(1), frame: TabFrames.frame)
    let changes = tabs.settle(tabListing([2: 1]), tracked: trackedTabs(2))
    #expect(held)
    #expect(changes == [.destroyed(WindowID(1))])
  }

  @Test func aWindowMergedIntoAnothersGroupIsTabbed() {
    var tabs = TabGroups(listing: tabListing([1: 1, 2: 1]), main: WindowID(1))
    let opened = tabs.open()
    let changes = tabs.settle(tabListing([1: 2]), tracked: trackedTabs(1, 2))
    #expect(opened)
    #expect(changes == [.tabbed(WindowID(2))])
    #expect(tabs.hidden == [WindowID(2)])
  }

  @Test func aWindowLeavingWhileNoTabsAreGainedIsLeftAloneAsOnAnotherSpace() {
    var tabs = TabGroups(listing: tabListing([1: 1, 2: 1]), main: WindowID(1))
    _ = tabs.open()
    let changes = tabs.settle(tabListing([1: 1]), tracked: trackedTabs(1, 2))
    #expect(changes.isEmpty)
    #expect(tabs.hidden.isEmpty)
  }

  @Test func aFocusWithNoWindowLeavingReadsOnlyTheNewMainWindow() {
    var tabs = TabGroups(listing: tabListing([1: 1, 2: 1]), main: WindowID(1))
    tabs.mainChanged(to: WindowID(2))
    #expect(tabs.windowsToRead(listed: [WindowID(1), WindowID(2)]) == [WindowID(2)])
  }

  @Test func aFocusWithoutAMainWindowChangeOrAWindowLeavingReadsNoTabs() {
    var tabs = TabGroups(listing: tabListing([1: 1, 2: 1]), main: WindowID(1))
    _ = tabs.open()
    #expect(tabs.windowsToRead(listed: [WindowID(1), WindowID(2)]).isEmpty)
  }

  @Test func closingTheShownTabOfAGroupOpenSinceBeforeStartShowsTheLastTabInItsPlace() {
    var tabs = TabGroups(listing: tabListing([1: 2]), main: WindowID(1))
    tabs.mainChanged(to: WindowID(5))
    _ = tabs.holds(firstSeen: WindowID(5))
    _ = tabs.holds(destroyed: WindowID(1), frame: TabFrames.frame)
    let changes = tabs.settle(tabListing([5: 1]), tracked: trackedTabs(5))
    #expect(changes == [tabReplaced(1, with: 5)])
  }

  @Test func aTabShownFromHidingHasItsTabsCountedSoNoWindowLeavingLooksMerged() {
    var tabs = twoTabs()
    tabs.mainChanged(to: WindowID(1))
    _ = tabs.settle(tabListing([1: 2, 9: 1]), tracked: trackedTabs(1, 2, 9))
    _ = tabs.open()
    let changes = tabs.settle(tabListing([1: 2]), tracked: trackedTabs(1, 2, 9))
    #expect(changes.isEmpty, "window 9 went to another Space")
  }

  @Test func aMergeAfterATabMovedOutIsSeen() {
    var tabs = twoTabs()
    tabs.mainChanged(to: WindowID(1))
    _ = tabs.settle(tabListing([1: 1, 2: 1]), tracked: trackedTabs(1, 2))
    _ = tabs.open()
    let toRead = tabs.windowsToRead(listed: [WindowID(2)])
    let changes = tabs.settle(tabListing([2: 2]), tracked: trackedTabs(1, 2))
    #expect(toRead == [WindowID(2)])
    #expect(changes == [.tabbed(WindowID(1))])
  }

  @Test func aHiddenTabClosingHasTheCountsReadAtTheNextSettle() {
    var tabs = twoTabs()
    _ = tabs.holds(destroyed: WindowID(1), frame: TabFrames.frame)
    _ = tabs.open()
    #expect(tabs.windowsToRead(listed: [WindowID(2)]) == [WindowID(2)])
    _ = tabs.settle(tabListing([2: 1]), tracked: trackedTabs(2))
    _ = tabs.open()
    #expect(tabs.windowsToRead(listed: [WindowID(2)]).isEmpty, "read once")
  }

  @Test func aHiddenTabClosingDuringABurstHasTheCountsReadAtTheNextSettle() {
    var tabs = twoTabs()
    _ = tabs.open()
    _ = tabs.holds(destroyed: WindowID(1), frame: TabFrames.frame)
    _ = tabs.settle(tabListing([2: 1]), tracked: trackedTabs(2))
    _ = tabs.open()
    #expect(tabs.windowsToRead(listed: [WindowID(2)]) == [WindowID(2)])
  }

  @Test func aWindowListedForTheFirstTimeHasItsTabsCounted() {
    var tabs = TabGroups(listing: tabListing([1: 1]), main: WindowID(1))
    _ = tabs.open()
    #expect(tabs.windowsToRead(listed: [WindowID(1), WindowID(7)]) == [WindowID(7)])
  }

  @Test func aTabSelectedInAWindowThatWasntMainTakesItsPlace() {
    var tabs = twoTabs()
    _ = tabs.settle(
      tabListing([2: 2, 5: 1], frames: [5: TabFrames.elsewhere]), tracked: trackedTabs(1, 2, 5))
    tabs.mainChanged(to: WindowID(5))
    _ = tabs.settle(
      tabListing([2: 2, 5: 1], frames: [5: TabFrames.elsewhere]), tracked: trackedTabs(1, 2, 5))
    tabs.mainChanged(to: WindowID(1))
    let changes = tabs.settle(
      tabListing([1: 2, 5: 1], frames: [5: TabFrames.elsewhere]), tracked: trackedTabs(1, 2, 5))
    #expect(changes == [tabReplaced(2, with: 1)])
  }

  @Test func theShownTabOfAWindowNotInFrontClosingShowsTheNextInItsPlace() {
    var tabs = twoTabs()
    let held = tabs.holds(destroyed: WindowID(2), frame: TabFrames.frame)
    #expect(held && tabs.isSettling, "an app with hidden tabs opens a burst")
    let changes = tabs.settle(tabListing([1: 1]), tracked: trackedTabs(1))
    #expect(changes == [tabReplaced(2, with: 1)])
  }

  @Test func aWindowOpenedAndClosedWithinABurstIsNeverReported() {
    var tabs = TabGroups(listing: tabListing([1: 1]), main: WindowID(1))
    _ = tabs.open()
    _ = tabs.holds(firstSeen: WindowID(4))
    _ = tabs.holds(destroyed: WindowID(4), frame: nil)
    #expect(tabs.settle(tabListing([1: 1]), tracked: trackedTabs(1)).isEmpty)
  }

  @Test func anAppQuittingReportsOnlyTheHeldWindowsItHadReported() {
    var tabs = TabGroups(listing: tabListing([1: 1, 2: 1]), main: WindowID(1))
    _ = tabs.open()
    _ = tabs.holds(firstSeen: WindowID(4))
    _ = tabs.holds(destroyed: WindowID(4), frame: nil)
    _ = tabs.holds(destroyed: WindowID(2), frame: TabFrames.frame)
    #expect(tabs.abandon() == [.destroyed(WindowID(2))])
    #expect(!tabs.isSettling)
  }

  @Test func aHiddenTabListedAgainHasItsFrameRead() {
    var tabs = twoTabs()
    _ = tabs.open()
    #expect(tabs.framesToRead(listed: [WindowID(1), WindowID(2)]) == [WindowID(1)])
  }

  @Test func aTabWhoseReportFailedIsReportedAtTheNextSettle() {
    var tabs = twoTabs()
    tabs.reportFailed(WindowID(2))
    _ = tabs.open()
    let changes = tabs.settle(tabListing([2: 2]), tracked: trackedTabs(1, 2))
    #expect(changes == [.created(WindowID(2))])
  }

  @Test func aWindowLeavingReadsTheWindowsListedBothTimes() {
    var tabs = TabGroups(listing: tabListing([1: 1, 2: 1, 3: 1]), main: WindowID(1))
    tabs.mainChanged(to: WindowID(4))
    _ = tabs.holds(firstSeen: WindowID(4))
    #expect(
      tabs.windowsToRead(listed: [WindowID(1), WindowID(2), WindowID(4)])
        == [WindowID(1), WindowID(2), WindowID(4)])
  }

  @Test func outsideABurstNothingIsHeld() {
    var tabs = TabGroups(listing: tabListing([1: 1]), main: WindowID(1))
    let heldCreated = tabs.holds(firstSeen: WindowID(3))
    let heldDestroyed = tabs.holds(destroyed: WindowID(1), frame: TabFrames.frame)
    let changes = tabs.settle(tabListing([1: 1]), tracked: trackedTabs(1))
    #expect(!heldCreated && !heldDestroyed)
    #expect(changes.isEmpty)
  }
}
