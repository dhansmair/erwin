import Testing

@testable import ErwinCore

@Suite("Workspace: where the focus goes from a window that leaves")
struct WorkspaceSuccessorTests {
  @Test(arguments: [
    (leaving: UInt32(1), successor: UInt32(2)),
    (leaving: 2, successor: 3),
    (leaving: 3, successor: 2),
  ])
  func aTiledWindowIsFollowedByTheNextOrTheNewLast(leaving: UInt32, successor: UInt32) {
    let workspace = makeWorkspace(1, 2, 3)
    #expect(workspace.successor(of: WindowID(leaving)) == WindowID(successor))
  }

  // MARK: - On pages

  @Test(arguments: [
    (drawing: "A *B/C │ D", into: "A *C │ D"), (drawing: "A B/*C │ D", into: "A *B │ D"),
    (drawing: "*A B/C │ D", into: "*B C │ D"),
  ])
  func aWindowLeftOnThePageComesBeforeThePagesBeside(drawing: String, into: String) throws {
    var workspace = Workspace(drawn: drawing)
    try workspace.remove(#require(workspace.focused))
    #expect(workspace.drawing == into)
  }

  @Test func withThePageGoneItIsTheWindowLastUsedOnTheOneBefore() {
    var workspace = Workspace(drawn: "A/B C/D │ *E │ F")
    for window: UInt32 in [6, 2, 5] { workspace.setFocus(WindowID(window)) }
    workspace.remove(WindowID(5))
    #expect(workspace.drawing == "A/*B C/D │ F")
  }

  @Test(arguments: [UInt32(2), 3])
  func theAppsPickBeforeTheCloseLeavesTheWindowTheUserCameFrom(pick: UInt32) {
    var workspace = Workspace(drawn: "A/B C/D │ E")
    for window: UInt32 in [1, 2, 5, pick, pick] { workspace.setFocus(WindowID(window)) }
    #expect(workspace.successor(of: WindowID(5)) == WindowID(2))
    workspace.hide(WindowID(5))
    #expect(workspace.successor(of: WindowID(5)) == WindowID(2))
  }

  @Test func aTabTakingThePlaceOfTheWindowTheUserCameFromIsTheSuccessor() {
    var workspace = Workspace(drawn: "A/B C/D │ E")
    for window: UInt32 in [2, 5, 3] { workspace.setFocus(WindowID(window)) }
    workspace.replace(WindowID(2), with: WindowID(9))
    #expect(workspace.successor(of: WindowID(5)) == WindowID(9))
  }

  @Test func fromTheFirstPageItGoesToTheOneAfter() {
    var workspace = Workspace(drawn: "*A │ B C")
    workspace.remove(WindowID(1))
    #expect(workspace.drawing == "*B C")
  }

  @Test func aHiddenAndAFloatedWindowHandItOnAsAClosedOneDoes() {
    for leave in [{ $0.hide(WindowID(3)) }, { $0.float(WindowID(3)) }]
      as [(inout Workspace) -> Bool]
    {
      var workspace = Workspace(drawn: "A B/*C │ D")
      #expect(leave(&workspace))
      #expect(workspace.focused == WindowID(2))
    }
  }

  @Test func aClosedWindowAndItsSuccessorAgreeWhereverItIs() {
    for window in windowIDs(count: 6) {
      var workspace = Workspace(drawn: "A B/C │ D │ E F")
      workspace.setFocus(window)
      let successor = workspace.successor(of: window)
      workspace.remove(window)
      #expect(workspace.focused == successor)
    }
  }

  // MARK: - Without one

  @Test func theOnlyWindowHasNone() {
    #expect(makeWorkspace(1).successor(of: WindowID(1)) == nil)
  }

  @Test func aWindowOffTheWorkspaceHasNone() {
    #expect(makeWorkspace(1, 2).successor(of: WindowID(9)) == nil)
  }

  @Test func aFloatingWindowHasNone() {
    var workspace = makeWorkspace(1, 2, 3)
    workspace.float(WindowID(2))
    #expect(workspace.successor(of: WindowID(2)) == nil)
  }

  // MARK: - Hidden before it closes

  @Test func aHiddenWindowKeepsItsSuccessorWhateverIsFocusedSince() {
    var workspace = makeWorkspace(1, 2, 3)
    workspace.setFocus(WindowID(2))
    workspace.hide(WindowID(2))
    workspace.setFocus(WindowID(1))
    #expect(workspace.successor(of: WindowID(2)) == WindowID(3))
  }

  @Test func aTabTakingTheSuccessorsPlaceIsTheSuccessor() {
    var workspace = makeWorkspace(1, 2, 3)
    workspace.setFocus(WindowID(2))
    workspace.hide(WindowID(2))
    workspace.replace(WindowID(3), with: WindowID(9))
    #expect(workspace.successor(of: WindowID(2)) == WindowID(9))
  }

  @Test func aTabTakingTheHiddenWindowsPlaceKeepsItsSuccessor() {
    var workspace = makeWorkspace(1, 2, 3)
    workspace.setFocus(WindowID(2))
    workspace.hide(WindowID(2))
    workspace.replace(WindowID(2), with: WindowID(9))
    #expect(workspace.successor(of: WindowID(9)) == WindowID(3))
    #expect(workspace.successor(of: WindowID(2)) == nil)
  }

  @Test func aWindowShownAgainAndFloatedHasNone() {
    var workspace = makeWorkspace(1, 2, 3)
    workspace.setFocus(WindowID(2))
    workspace.hide(WindowID(2))
    workspace.show(WindowID(2))
    workspace.float(WindowID(2))
    #expect(workspace.successor(of: WindowID(2)) == nil)
  }

  @Test func aWindowHiddenAfterTheFocusLeftItHasOneToo() {
    var workspace = makeWorkspace(1, 2, 3)
    workspace.setFocus(WindowID(2))
    workspace.setFocus(WindowID(1))
    workspace.hide(WindowID(2))
    #expect(workspace.successor(of: WindowID(2)) == WindowID(3))
  }

  @Test func aSuccessorHiddenTooIsNone() {
    var workspace = makeWorkspace(1, 2, 3)
    workspace.setFocus(WindowID(2))
    workspace.hide(WindowID(2))
    workspace.hide(WindowID(3))
    #expect(workspace.successor(of: WindowID(2)) == nil)
  }

  @Test func aFloatingWindowIsSkipped() {
    var workspace = makeWorkspace(1, 2, 3)
    workspace.float(WindowID(2))
    #expect(workspace.successor(of: WindowID(1)) == WindowID(3))
  }
}
