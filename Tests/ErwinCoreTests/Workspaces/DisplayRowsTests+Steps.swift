import Testing

@testable import ErwinCore

/// Two displays, workspaces 1 to 4 on the laptop and 5 to 8 on the external display.
@Suite("DisplayRows: how far prev and next reach")
struct DisplayRowsStepsTests {
  private let laptop = DisplayKey("laptop")
  private let external = DisplayKey("external")

  private func rows(_ keys: [DisplayKey]? = nil) -> DisplayRows {
    DisplayRows(keys: keys ?? [laptop, external], configured: [[1, 2, 3, 4], [5, 6, 7, 8]])
  }

  @Test(arguments: [
    (2, WorkspaceTarget.next, 3), (2, .prev, 1),
    (4, .next, 1), (1, .prev, 4),
    (8, .next, 5), (5, .prev, 8),
  ])
  func withinADisplayTheyWrapAroundItsRow(from: Int, target: WorkspaceTarget, number: Int) {
    #expect(rows().number(of: target, within: .display, from: from) == number)
  }

  @Test(arguments: [
    (2, WorkspaceTarget.next, 3), (2, .prev, 1),
    (4, .next, 5), (5, .prev, 4),
    (8, .next, 1), (1, .prev, 8),
  ])
  func withinAllTheyGoOnToTheNextDisplay(from: Int, target: WorkspaceTarget, number: Int) {
    #expect(rows().number(of: target, within: .all, from: from) == number)
  }

  @Test(arguments: StepScope.allCases)
  func aNumberNamesItselfWhateverTheScope(scope: StepScope) {
    #expect(rows().number(of: .number(7), within: scope, from: 2) == 7)
    #expect(rows().number(of: .number(9), within: scope, from: 2) == nil)
  }

  @Test func withinAWorkspaceTheyReachNoOther() {
    #expect(rows().number(of: .next, within: .workspace, from: 2) == nil)
  }

  @Test func withOneDisplayAllIsTheDisplay() {
    let rows = rows([laptop])
    #expect(rows.number(of: .next, within: .all, from: 8) == 1)
    #expect(rows.number(of: .prev, within: .all, from: 1) == 8)
  }

  @Test func theyFollowTheRowsNotTheNumbers() throws {
    var rows = rows()
    try rows.moveWorkspace(number: 2, to: external)
    #expect(rows.entries.map(\.row.numbers) == [[1, 3, 4], [2, 5, 6, 7, 8]])
    #expect(rows.number(of: .next, within: .all, from: 1) == 3)
    #expect(rows.number(of: .next, within: .all, from: 4) == 2)
    #expect(rows.number(of: .prev, within: .display, from: 2) == 8)
  }

  @Test(arguments: [StepScope.display, .all])
  func fromAWorkspaceNoDisplayHasTheyNameNone(scope: StepScope) {
    #expect(rows().number(of: .next, within: scope, from: 9) == nil)
  }
}
