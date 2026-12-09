import Testing

@testable import ErwinCore

/// Two displays; the first shows workspace 1 with windows 1 and 2, its workspace 2 holds 3, the
/// second display shows workspace 3 with window 4.
@Suite("DisplayRows: a window replaced")
struct DisplayRowsReplaceTests {
  private let first = DisplayKey("first")
  private let second = DisplayKey("second")

  private func rows() -> DisplayRows {
    var rows = DisplayRows(keys: [first, second], configured: [[1, 2], [3]])
    rows[0][0].sync(eligible: ids(1, 2))
    rows[0][1].sync(eligible: ids(3))
    rows[1][0].sync(eligible: ids(4))
    return rows
  }

  @Test(arguments: [(old: UInt32(2), position: 0, index: 0), (3, 0, 1), (4, 1, 0)])
  func theNewWindowTakesTheOldOnesPlaceOnItsWorkspace(old: UInt32, position: Int, index: Int) {
    var rows = rows()
    let replaced = rows.replace(WindowID(old), with: WindowID(9))
    #expect(replaced)
    #expect(rows.location(holding: WindowID(9))! == (position, index))
    #expect(rows.location(holding: WindowID(old)) == nil)
  }

  @Test func aWindowOnNoWorkspaceIsNoChange() {
    var rows = rows()
    let before = rows
    let replaced = rows.replace(WindowID(7), with: WindowID(9))
    #expect(!replaced)
    #expect(rows == before)
  }

  @Test func aNewWindowAlreadyOnAWorkspaceLeavesItForTheOldOnesPlace() {
    var rows = rows()
    let replaced = rows.replace(WindowID(2), with: WindowID(4))
    #expect(replaced)
    #expect(rows[0][0].members == ids(1, 4))
    #expect(rows[1][0].members.isEmpty)
  }

  @Test func aWindowAwaySwitchingTabsComesBackToItsPlace() {
    var rows = rows()
    rows[0][0].insert(WindowID(5))
    rows[0][0].setFocus(WindowID(5))
    rows.moveWindow(WindowID(1), toNumber: 3)
    rows.replace(WindowID(1), with: WindowID(9))
    rows.moveWindow(WindowID(9), toNumber: 1)
    #expect(rows[0][0].windows == ids(9, 2, 5))
  }

  @Test func aWindowAPlaceComesAfterSwitchingTabsKeepsIt() {
    var rows = rows()
    rows[0][0].insert(WindowID(5))
    rows.moveWindow(WindowID(2), toNumber: 3)
    rows.replace(WindowID(1), with: WindowID(9))
    rows[0][0].setFocus(WindowID(5))
    rows.moveWindow(WindowID(2), toNumber: 1)
    #expect(rows[0][0].windows == ids(9, 2, 5))
  }
}
