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

  /// `rows()` with windows: `windows[n]` on workspace `n`, the focus on the first of each, and
  /// workspace `shown` on screen on its display, which is the focused one.
  private func rows(windows: [Int: [UInt32]], shown: Int) -> DisplayRows {
    var rows = rows()
    for (number, ids) in windows {
      guard let location = rows.location(ofNumber: number) else { continue }
      rows[location.position][location.index].sync(eligible: ids.map(WindowID.init))
      if let first = ids.first { rows[location.position].setFocus(WindowID(first)) }
    }
    if let location = rows.location(ofNumber: shown) {
      rows[location.position].select(location.index)
      rows.focus(rows.keys[location.position])
    }
    return rows
  }

  @Test(arguments: [StepScope.display, .all])
  func aWalkThatDoesNotWrapStaysInTheWorkspace(scope: StepScope) {
    let rows = rows(windows: [2: [1, 2], 3: [3]], shown: 2)
    #expect(rows.windowStep(.next, within: scope, skippingFloating: false) == .inWorkspace)
  }

  @Test func withinAWorkspaceTheWalkWraps() {
    var rows = rows(windows: [2: [1, 2], 3: [3]], shown: 2)
    rows[0].setFocus(WindowID(2))
    #expect(rows.windowStep(.next, within: .workspace, skippingFloating: false) == .inWorkspace)
  }

  @Test func pastTheLastWindowItEntersTheNextWorkspaceAtItsFirst() {
    var rows = rows(windows: [2: [1, 2], 3: [3, 4]], shown: 2)
    rows[0].setFocus(WindowID(2))
    #expect(
      rows.windowStep(.next, within: .display, skippingFloating: false)
        == .onWorkspace(number: 3, window: WindowID(3)))
  }

  @Test func beforeTheFirstWindowItEntersThePreviousWorkspaceAtItsLast() {
    let rows = rows(windows: [2: [1, 2], 3: [3, 4]], shown: 3)
    #expect(
      rows.windowStep(.prev, within: .display, skippingFloating: false)
        == .onWorkspace(number: 2, window: WindowID(2)))
  }

  @Test func emptyWorkspacesAreSkipped() {
    let rows = rows(windows: [1: [1], 4: [4]], shown: 1)
    #expect(
      rows.windowStep(.next, within: .display, skippingFloating: false)
        == .onWorkspace(number: 4, window: WindowID(4)))
  }

  @Test func withinAllItGoesOnToTheNextDisplay() {
    let rows = rows(windows: [4: [1], 6: [6]], shown: 4)
    #expect(
      rows.windowStep(.next, within: .display, skippingFloating: false) == .inWorkspace,
      "workspace 4 is the laptop's only one with a window")
    #expect(
      rows.windowStep(.next, within: .all, skippingFloating: false)
        == .onWorkspace(number: 6, window: WindowID(6)))
  }

  @Test func fromAnEmptyWorkspaceItGoesOnAtOnce() {
    let rows = rows(windows: [3: [3]], shown: 1)
    #expect(
      rows.windowStep(.next, within: .display, skippingFloating: false)
        == .onWorkspace(number: 3, window: WindowID(3)))
  }

  @Test func theFirstWindowNeverLeavesTheWorkspace() {
    let rows = rows(windows: [3: [3]], shown: 1)
    #expect(rows.windowStep(.main, within: .all, skippingFloating: false) == .inWorkspace)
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
