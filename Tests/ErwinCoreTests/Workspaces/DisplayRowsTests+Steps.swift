import Testing

@testable import ErwinCore

/// Two displays, workspaces 1 to 4 on the laptop and 5 to 8 on the external display.
@Suite("DisplayRows: prev and next across displays")
struct DisplayRowsStepsTests {
  private let laptop = DisplayKey("laptop")
  private let external = DisplayKey("external")

  private func rows(_ keys: [DisplayKey]? = nil) -> DisplayRows {
    DisplayRows(keys: keys ?? [laptop, external], configured: [[1, 2, 3, 4], [5, 6, 7, 8]])
  }

  @Test(arguments: [
    (2, WorkspaceTarget.next, 3), (2, .prev, 1),
    (4, .next, 5), (5, .prev, 4),
    (8, .next, 1), (1, .prev, 8),
    (2, .number(7), 7),
  ])
  func aTargetNamesAWorkspaceOnAnyDisplay(from: Int, target: WorkspaceTarget, number: Int) {
    #expect(rows().number(of: target, from: from) == number)
  }

  @Test func withOneDisplayTheyWrapAroundItsRow() {
    let rows = rows([laptop])
    #expect(rows.number(of: .next, from: 8) == 1)
    #expect(rows.number(of: .prev, from: 1) == 8)
  }

  @Test func theyFollowTheRowsNotTheNumbers() throws {
    var rows = rows()
    try rows.moveWorkspace(number: 2, to: external)
    #expect(rows.entries.map(\.row.numbers) == [[1, 3, 4], [2, 5, 6, 7, 8]])
    #expect(rows.number(of: .next, from: 1) == 3)
    #expect(rows.number(of: .next, from: 4) == 2)
    #expect(rows.number(of: .prev, from: 2) == 4)
  }

  @Test(arguments: [(9, WorkspaceTarget.next), (1, .number(9))])
  func aWorkspaceNoDisplayHasNamesNone(from: Int, target: WorkspaceTarget) {
    #expect(rows().number(of: target, from: from) == nil)
  }
}
