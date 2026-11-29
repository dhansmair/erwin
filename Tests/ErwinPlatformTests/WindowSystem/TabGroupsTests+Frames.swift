import CoreGraphics
import ErwinCore
import Testing

@testable import ErwinPlatform

/// Where a window first seen opens, which tells a new tab from a window of its own.
@Suite("TabGroups: frames")
struct TabGroupsFramesTests {
  @Test func aNewTabIsRecognisedWhereverTheWindowWasMovedSince() {
    var tabs = TabGroups(listing: tabListing([1: 1]))
    tabs.mainChanged(to: WindowID(2))
    _ = tabs.holds(firstSeen: WindowID(2))
    let changes = tabs.settle(
      tabListing([2: 2], frames: [2: TabFrames.elsewhere]),
      tracked: trackedTabs(1, 2, frames: [1: TabFrames.elsewhere]))
    #expect(changes == [tabReplaced(1, with: 2)])
  }

  @Test func aNewTabTallerThanTheWindowItOpensOverTakesItsPlaceAsInFinder() {
    var tabs = TabGroups(listing: tabListing([1: 1]))
    tabs.mainChanged(to: WindowID(2))
    _ = tabs.holds(firstSeen: WindowID(2))
    let taller = CGRect(x: 100, y: 50, width: 400, height: 308)
    let changes = tabs.settle(tabListing([2: 2], frames: [2: taller]), tracked: trackedTabs(1, 2))
    #expect(changes == [tabReplaced(1, with: 2)])
  }

  /// Measured: Terminal grows a window for its tab bar and fits it on the display, moving its
  /// top up, in the bottom half of a display and filling it.
  @Test(arguments: [
    (
      CGRect(x: 809, y: -652, width: 1199, height: 640),
      CGRect(x: 809, y: -685, width: 1199, height: 685)
    ),
    (
      CGRect(x: -539, y: -1404, width: 2550, height: 1399),
      CGRect(x: -539, y: -1410, width: 2550, height: 1410)
    ),
  ])
  func aFirstTabWhoseTopMovedUpTakesItsPlaceAsInTerminal(window: CGRect, tab: CGRect) {
    var tabs = TabGroups(listing: tabListing([1: 1], frames: [1: window]))
    tabs.mainChanged(to: WindowID(2))
    _ = tabs.holds(firstSeen: WindowID(2))
    let changes = tabs.settle(
      tabListing([2: 2], frames: [2: tab]), tracked: trackedTabs(1, 2, frames: [1: window]))
    #expect(changes == [tabReplaced(1, with: 2)])
  }

  /// More than a tab bar higher, or lower at all, is a window of its own: on another Space, say.
  @Test(arguments: [-51.0, 2.0])
  func aWindowFirstSeenWithItsTopFarFromTheWindowsIsANewWindow(shift: Double) {
    var tabs = TabGroups(listing: tabListing([1: 1]))
    tabs.mainChanged(to: WindowID(6))
    _ = tabs.holds(firstSeen: WindowID(6))
    let moved = TabFrames.frame.offsetBy(dx: 0, dy: shift)
    let changes = tabs.settle(tabListing([6: 2], frames: [6: moved]), tracked: trackedTabs(1, 6))
    #expect(changes == [.created(WindowID(6))])
  }

  /// Without a tab bar, only the very frame of a window that left, which showed a tab group, makes
  /// a window first seen a tab: the last one left of a group whose shown tab is closing (#157).
  @Test func aWindowFirstSeenWithoutTabsInTheFrameOfAGroupThatLeftTakesItsPlace() {
    var tabs = TabGroups(listing: tabListing([1: 2]))
    tabs.mainChanged(to: WindowID(6))
    _ = tabs.holds(firstSeen: WindowID(6))
    let changes = tabs.settle(tabListing([6: 1]), tracked: trackedTabs(1, 6))
    #expect(changes == [tabReplaced(1, with: 6)])
    #expect(tabs.hidden == [WindowID(1)])
  }

  /// Only a tab group has a tab to move out: in an app without one, a window first seen where a
  /// window was last read, which has moved since (erwind's own move, not read back yet), is a
  /// window of its own.
  @Test func aWindowFirstSeenWhereAWindowWithoutTabsWasIsANewWindow() {
    var tabs = TabGroups(listing: tabListing([1: 1]))
    _ = tabs.open()
    _ = tabs.holds(firstSeen: WindowID(2))
    let changes = tabs.settle(
      tabListing([1: 1, 2: 1], frames: [1: TabFrames.elsewhere]), tracked: trackedTabs(1, 2))
    #expect(changes == [.created(WindowID(2))])
  }

  /// A group that kept its tabs had none moved out: a window first seen where it was is a window
  /// of its own, though the group has moved away since (a floating group the user carried off).
  @Test func aWindowFirstSeenWhereAGroupThatKeptItsTabsWasIsANewWindow() {
    var tabs = TabGroups(listing: tabListing([1: 2]))
    _ = tabs.open()
    _ = tabs.holds(firstSeen: WindowID(2))
    let changes = tabs.settle(
      tabListing([1: 2, 2: 1], frames: [1: TabFrames.elsewhere]), tracked: trackedTabs(1, 2))
    #expect(changes == [.created(WindowID(2))])
  }

  /// Beside a window first seen, only a window with a tab group may have had a tab moved out of
  /// it, so only its frame is read with the new one's.
  @Test func aWindowFirstSeenHasItsFrameReadWithOnlyTheWindowsWithTabs() {
    var tabs = TabGroups(listing: tabListing([1: 1, 2: 2]))
    _ = tabs.open()
    _ = tabs.holds(firstSeen: WindowID(3))
    let frames = tabs.framesToRead(listed: [WindowID(1), WindowID(2), WindowID(3)])
    #expect(frames == [WindowID(2), WindowID(3)])
  }

  /// The window that left showed no tab group in the second case: as a window leaving full screen
  /// leaves a window of its frame behind.
  @Test(arguments: [(tabs: 2, frame: TabFrames.elsewhere), (tabs: 1, frame: TabFrames.frame)])
  func aWindowFirstSeenWithoutTabsOrInAFrameOfItsOwnIsANewWindow(tabs count: Int, frame: CGRect) {
    var tabs = TabGroups(listing: tabListing([1: 1]))
    tabs.mainChanged(to: WindowID(6))
    _ = tabs.holds(firstSeen: WindowID(6))
    let changes = tabs.settle(
      tabListing([6: count], frames: [6: frame]), tracked: trackedTabs(1, 6))
    #expect(changes == [.created(WindowID(6))])
    #expect(tabs.hidden.isEmpty)
  }
}
