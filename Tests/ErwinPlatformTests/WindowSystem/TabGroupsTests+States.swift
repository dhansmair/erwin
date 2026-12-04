import CoreGraphics
import ErwinCore
import Testing

@testable import ErwinPlatform

/// What a settle concludes from the states it compares, whichever notifications opened the burst.
@Suite("TabGroups: from states")
struct TabGroupsStatesTests {
  /// Finder sends a new tab's focus first; a settle may come before its main window change (#153).
  @Test func aNewTabTakesTheShownTabsPlaceWithoutAMainWindowChange() {
    var tabs = TabGroups(listing: tabListing([1: 1]))
    _ = tabs.open()
    _ = tabs.holds(firstSeen: WindowID(2))
    let changes = tabs.settle(tabListing([2: 2]), tracked: trackedTabs(1, 2))
    #expect(changes == [tabReplaced(1, with: 2)])
    #expect(tabs.hidden == [WindowID(1)])
  }

  /// Move Tab to New Window: the group shows its other tab where the moved one was (#151).
  @Test func aHiddenTabListedWhereAMovedWindowWasTakesItsPlace() {
    var tabs = TabGroups(listing: tabListing([1: 1]))
    _ = tabs.open()
    _ = tabs.holds(firstSeen: WindowID(2))
    _ = tabs.settle(tabListing([2: 2]), tracked: trackedTabs(1, 2))
    _ = tabs.open()
    let changes = tabs.settle(
      tabListing([1: 1, 2: 1], frames: [2: TabFrames.elsewhere]), tracked: trackedTabs(1, 2))
    #expect(changes == [tabReplaced(2, with: 1), .created(WindowID(2))])
    #expect(tabs.hidden.isEmpty)
  }

  /// The same with a group open since before erwind started, whose other tab it never saw.
  @Test func aWindowFirstSeenWhereAMovedWindowWasTakesItsPlace() {
    var tabs = TabGroups(listing: tabListing([1: 2]))
    _ = tabs.open()
    _ = tabs.holds(firstSeen: WindowID(2))
    let changes = tabs.settle(
      tabListing([1: 1, 2: 1], frames: [1: TabFrames.elsewhere]), tracked: trackedTabs(1, 2))
    #expect(changes == [tabReplaced(1, with: 2), .created(WindowID(1))])
  }

  @Test func aHiddenTabListedAgainBesideAWindowThatStayedIsNew() {
    var tabs = TabGroups(listing: tabListing([1: 1]))
    _ = tabs.open()
    _ = tabs.holds(firstSeen: WindowID(2))
    _ = tabs.settle(tabListing([2: 2]), tracked: trackedTabs(1, 2))
    _ = tabs.open()
    let changes = tabs.settle(
      tabListing([1: 1, 2: 1], frames: [1: TabFrames.elsewhere]), tracked: trackedTabs(1, 2))
    #expect(changes == [.created(WindowID(1))])
  }

  /// A group open since before erwind started: closing its shown tab may change no main window.
  @Test func aCloseIsHeldInAnAppWithAGroupOpenBeforeStart() {
    var tabs = TabGroups(listing: tabListing([1: 2]))
    #expect(tabs.hasGroups)
    let isHeld = tabs.holds(destroyed: WindowID(1), frame: TabFrames.frame)
    #expect(isHeld)
    #expect(tabs.isSettling)
  }

  @Test func aCloseIsReportedAtOnceInAnAppWithoutGroups() {
    var tabs = TabGroups(listing: tabListing([1: 1]))
    let isHeld = tabs.holds(destroyed: WindowID(1), frame: TabFrames.frame)
    #expect(!isHeld)
  }

  /// A read that came up short (an app busy with a new tab listing nothing) mustn't hide the
  /// shown tab from the next new tab.
  @Test func aNewTabAfterAReadThatListedNothingTakesTheShownTabsPlace() {
    var tabs = TabGroups(listing: tabListing([1: 1]))
    _ = tabs.open()
    _ = tabs.holds(firstSeen: WindowID(2))
    _ = tabs.settle(tabListing([2: 2]), tracked: trackedTabs(1, 2))
    _ = tabs.open()
    #expect(tabs.settle(tabListing([:]), tracked: trackedTabs(1, 2)).isEmpty)
    _ = tabs.open()
    _ = tabs.holds(firstSeen: WindowID(3))
    let changes = tabs.settle(tabListing([3: 3]), tracked: trackedTabs(1, 2, 3))
    #expect(changes == [tabReplaced(2, with: 3)])
  }

  /// Window 3 left the list before (to another Space) in the group's place: a tab moved out of the
  /// group, the tab shown takes the moved one's place, not 3's.
  @Test func aTabShownAfterAMoveOutLeavesAWindowAwayLongerAlone() {
    var tabs = TabGroups(listing: tabListing([1: 1, 3: 1]))
    _ = tabs.open()
    _ = tabs.settle(tabListing([1: 1]), tracked: trackedTabs(1, 3))
    _ = tabs.open()
    _ = tabs.holds(firstSeen: WindowID(2))
    _ = tabs.settle(tabListing([2: 2]), tracked: trackedTabs(1, 2, 3))
    _ = tabs.open()
    let changes = tabs.settle(
      tabListing([1: 1, 2: 1], frames: [2: TabFrames.elsewhere]), tracked: trackedTabs(1, 2, 3))
    #expect(changes == [tabReplaced(2, with: 1), .created(WindowID(2))])
    #expect(tabs.hidden.isEmpty)
  }

  /// A hidden tab closed in a burst given up: its group's count is out of date, and is read at the
  /// next settle, or a later merge into the group would go unseen.
  @Test func aBurstGivenUpAfterAHiddenTabClosedLeavesTheCountsToRead() {
    var tabs = TabGroups(listing: tabListing([1: 1]))
    _ = tabs.open()
    _ = tabs.holds(firstSeen: WindowID(2))
    _ = tabs.settle(tabListing([2: 2]), tracked: trackedTabs(1, 2))
    _ = tabs.open()
    _ = tabs.holds(destroyed: WindowID(1), frame: TabFrames.frame)
    _ = tabs.giveUp()
    _ = tabs.open()
    #expect(tabs.windowsToRead(listed: [WindowID(2)]) == [WindowID(2)])
  }

  @Test func aBurstGivenUpReportsWhatItHeldAsItIs() {
    var tabs = TabGroups(listing: tabListing([1: 1]))
    _ = tabs.open()
    _ = tabs.holds(firstSeen: WindowID(2))
    #expect(tabs.giveUp() == [.created(WindowID(2))])
    #expect(!tabs.isSettling)
  }
}
