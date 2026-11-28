import CoreGraphics
import Testing
import TylerCore

@testable import TylerPlatform

/// Where a window first seen opens, which tells a new tab from a window of its own.
extension TabGroupsTests {
  @Test func aNewTabIsRecognisedWhereverTheWindowWasMovedSince() {
    var tabs = TabGroups(listing: listing([1: 1]), main: WindowID(1))
    tabs.mainChanged(to: WindowID(2))
    _ = tabs.holds(firstSeen: WindowID(2))
    let changes = tabs.settle(
      listing([2: 2], frames: [2: Self.elsewhere]),
      tracked: tracked(1, 2, frames: [1: Self.elsewhere]))
    #expect(changes == [replaced(1, with: 2)])
  }

  @Test func aNewTabTallerThanTheWindowItOpensOverTakesItsPlaceAsInFinder() {
    var tabs = TabGroups(listing: listing([1: 1]), main: WindowID(1))
    tabs.mainChanged(to: WindowID(2))
    _ = tabs.holds(firstSeen: WindowID(2))
    let taller = CGRect(x: 100, y: 50, width: 400, height: 308)
    let changes = tabs.settle(listing([2: 2], frames: [2: taller]), tracked: tracked(1, 2))
    #expect(changes == [replaced(1, with: 2)])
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
    var tabs = TabGroups(listing: listing([1: 1], frames: [1: window]), main: WindowID(1))
    tabs.mainChanged(to: WindowID(2))
    _ = tabs.holds(firstSeen: WindowID(2))
    let changes = tabs.settle(
      listing([2: 2], frames: [2: tab]), tracked: tracked(1, 2, frames: [1: window]))
    #expect(changes == [replaced(1, with: 2)])
  }

  /// More than a tab bar higher, or lower at all, is a window of its own: on another Space, say.
  @Test(arguments: [-51.0, 2.0])
  func aWindowFirstSeenWithItsTopFarFromTheWindowsIsANewWindow(shift: Double) {
    var tabs = TabGroups(listing: listing([1: 1]), main: WindowID(1))
    tabs.mainChanged(to: WindowID(6))
    _ = tabs.holds(firstSeen: WindowID(6))
    let moved = Self.frame.offsetBy(dx: 0, dy: shift)
    let changes = tabs.settle(listing([6: 2], frames: [6: moved]), tracked: tracked(1, 6))
    #expect(changes == [.created(WindowID(6))])
  }

  @Test(arguments: [(tabs: 2, frame: elsewhere), (tabs: 1, frame: frame)])
  func aWindowFirstSeenWithoutTabsOrInAFrameOfItsOwnIsANewWindow(tabs count: Int, frame: CGRect) {
    var tabs = TabGroups(listing: listing([1: 1]), main: WindowID(1))
    tabs.mainChanged(to: WindowID(6))
    _ = tabs.holds(firstSeen: WindowID(6))
    let changes = tabs.settle(listing([6: count], frames: [6: frame]), tracked: tracked(1, 6))
    #expect(changes == [.created(WindowID(6))])
    #expect(tabs.hidden.isEmpty)
  }
}
