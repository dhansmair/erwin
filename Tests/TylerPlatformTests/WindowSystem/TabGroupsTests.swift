import CoreGraphics
import Testing
import TylerCore

@testable import TylerPlatform

/// The sequences of `macos-behaviour.md` (Native tabs), as `AppConnection` hands them over.
@Suite("TabGroups")
struct TabGroupsTests {
  private typealias Listing = TabGroups.Listing

  /// Every window in the same frame, as the tabs of one group are.
  private func listing(_ counts: [UInt32: Int], frames: [UInt32: CGRect] = [:]) -> Listing {
    let windows = counts.keys.map(WindowID.init)
    return Listing(
      windows: Set(windows),
      tabCounts: Dictionary(uniqueKeysWithValues: counts.map { (WindowID($0.key), $0.value) }),
      frames: Dictionary(
        uniqueKeysWithValues: counts.keys.map { (WindowID($0), frames[$0] ?? Self.frame) }))
  }

  private static let frame = CGRect(x: 100, y: 50, width: 400, height: 300)

  private func tracked(_ ids: UInt32...) -> Set<WindowID> { Set(ids.map(WindowID.init)) }

  private func replaced(_ old: UInt32, with new: UInt32) -> TabGroups.Change {
    .replaced(WindowID(old), with: WindowID(new))
  }

  /// Window 1 with a second tab, 2, shown: 1 is hidden.
  private func twoTabs() -> TabGroups {
    var tabs = TabGroups(listing: listing([1: 1]), main: WindowID(1))
    _ = tabs.mainChanged(to: WindowID(2))
    _ = tabs.holds(created: WindowID(2))
    _ = tabs.settle(listing([2: 2]), tracked: tracked(1, 2))
    return tabs
  }

  @Test func aNewTabTakesTheShownTabsPlace() {
    var tabs = TabGroups(listing: listing([1: 1]), main: WindowID(1))
    let opened = tabs.mainChanged(to: WindowID(2))
    let held = tabs.holds(created: WindowID(2))
    let changes = tabs.settle(listing([2: 2]), tracked: tracked(1, 2))
    #expect(opened && held)
    #expect(changes == [replaced(1, with: 2)])
    #expect(tabs.hidden == [WindowID(1)])
  }

  @Test func selectingAHiddenTabSwapsTheTwo() {
    var tabs = twoTabs()
    _ = tabs.mainChanged(to: WindowID(1))
    let changes = tabs.settle(listing([1: 2]), tracked: tracked(1, 2))
    #expect(changes == [replaced(2, with: 1)])
    #expect(tabs.hidden == [WindowID(2)])
  }

  @Test func closingTheShownTabShowsTheNextInItsPlace() {
    var tabs = twoTabs()
    _ = tabs.mainChanged(to: WindowID(1))
    let held = tabs.holds(destroyed: WindowID(2))
    let changes = tabs.settle(listing([1: 1]), tracked: tracked(1))
    #expect(held)
    #expect(changes == [replaced(2, with: 1)])
    #expect(tabs.hidden.isEmpty)
  }

  @Test func aHiddenTabClosingIsNeverReported() {
    var tabs = twoTabs()
    let held = tabs.holds(destroyed: WindowID(1))
    #expect(held)
    #expect(tabs.hidden.isEmpty)
  }

  @Test func aTabMovedToANewWindowIsNew() {
    var tabs = twoTabs()
    _ = tabs.mainChanged(to: WindowID(1))
    let changes = tabs.settle(listing([1: 1, 2: 1]), tracked: tracked(1, 2))
    #expect(changes == [.created(WindowID(1))])
    #expect(tabs.hidden.isEmpty)
  }

  @Test func aWindowAlreadyReportedNeverTakesOverAsOnASpaceSwitch() {
    var tabs = TabGroups(listing: listing([1: 2]), main: WindowID(1))
    _ = tabs.mainChanged(to: WindowID(5))
    let changes = tabs.settle(listing([5: 2]), tracked: tracked(1, 5))
    #expect(changes.isEmpty)
    #expect(tabs.hidden.isEmpty)
  }

  @Test func aWindowFirstSeenWithAFrameOfItsOwnIsANewWindowAsOnASpaceSwitch() {
    var tabs = TabGroups(listing: listing([1: 1]), main: WindowID(1))
    _ = tabs.mainChanged(to: WindowID(6))
    _ = tabs.holds(created: WindowID(6))
    let elsewhere = CGRect(x: 700, y: 50, width: 400, height: 300)
    let changes = tabs.settle(listing([6: 2], frames: [6: elsewhere]), tracked: tracked(1, 6))
    #expect(changes == [.created(WindowID(6))])
    #expect(tabs.hidden.isEmpty)
  }

  @Test func aWindowFirstSeenWithoutATabMoreIsANewWindow() {
    var tabs = TabGroups(listing: listing([1: 1]), main: WindowID(1))
    _ = tabs.mainChanged(to: WindowID(6))
    _ = tabs.holds(created: WindowID(6))
    let changes = tabs.settle(listing([6: 1]), tracked: tracked(1, 6))
    #expect(changes == [.created(WindowID(6))])
    #expect(tabs.hidden.isEmpty)
  }

  @Test func aWindowClosingAsAnotherBecomesMainIsDestroyed() {
    var tabs = TabGroups(listing: listing([1: 1, 2: 1]), main: WindowID(1))
    _ = tabs.mainChanged(to: WindowID(2))
    let held = tabs.holds(destroyed: WindowID(1))
    let changes = tabs.settle(listing([2: 1]), tracked: tracked(2))
    #expect(held)
    #expect(changes == [.destroyed(WindowID(1))])
  }

  @Test func aWindowMergedIntoAnothersGroupIsTabbed() {
    var tabs = TabGroups(listing: listing([1: 1, 2: 1]), main: WindowID(1))
    let opened = tabs.open()
    let changes = tabs.settle(listing([1: 2]), tracked: tracked(1, 2))
    #expect(opened)
    #expect(changes == [.tabbed(WindowID(2))])
    #expect(tabs.hidden == [WindowID(2)])
  }

  @Test func aWindowLeavingWhileNoTabsAreGainedIsLeftAloneAsOnAnotherSpace() {
    var tabs = TabGroups(listing: listing([1: 1, 2: 1]), main: WindowID(1))
    _ = tabs.open()
    let changes = tabs.settle(listing([1: 1]), tracked: tracked(1, 2))
    #expect(changes.isEmpty)
    #expect(tabs.hidden.isEmpty)
  }

  @Test func outsideABurstNothingIsHeld() {
    var tabs = TabGroups(listing: listing([1: 1]), main: WindowID(1))
    let heldCreated = tabs.holds(created: WindowID(3))
    let heldDestroyed = tabs.holds(destroyed: WindowID(1))
    let changes = tabs.settle(listing([1: 1]), tracked: tracked(1))
    #expect(!heldCreated && !heldDestroyed)
    #expect(changes.isEmpty)
  }
}
