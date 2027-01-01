import Testing

@testable import ErwinCore

/// In `pages`, a window that leaves its slot and takes it again undoes what it changed.
@Suite("Workspace: coming back to a page")
struct WorkspaceComingBackTests {
  enum Way: CaseIterable {
    case hidden, floated, sentAway

    func leave(_ window: WindowID, _ workspace: inout Workspace) {
      switch self {
      case .hidden: workspace.hide(window)
      case .floated: workspace.float(window)
      case .sentAway: workspace.sendAway(window)
      }
    }

    func comeBack(_ window: WindowID, _ workspace: inout Workspace) {
      switch self {
      case .hidden: workspace.show(window)
      case .floated: workspace.tile(window)
      case .sentAway: workspace.insertReturning(window)
      }
    }
  }

  private static let drawings = [
    "*A/B C/D │ E │ F G", "A │ *B C/D │ E", "*A B │ C/D E/F", "A/B/C D │ *E/F G", "*A",
  ]

  /// With sizes of its own for each place.
  private func workspace(_ drawing: String) -> Workspace {
    var workspace = Workspace(drawn: drawing)
    workspace.update(\.pages) { state, windows in
      for (number, page) in state.shape(for: windows).pages.enumerated() {
        state.resize(
          page: number,
          to: ColumnWeights(
            columns: page.indices.map { Double($0 + 2) },
            rows: page.map { $0.heights.indices.map { Double($0 + 1) } }),
          for: windows)
      }
    }
    return workspace
  }

  @Test(arguments: drawings, Way.allCases)
  func everyWindowComesBackExactly(drawing: String, way: Way) {
    let before = workspace(drawing)
    for window in before.windows {
      var after = before
      way.leave(window, &after)
      #expect(after.windows == before.windows.filter { $0 != window })
      way.comeBack(window, &after)
      #expect(after.windows == before.windows, "\(drawing), window \(window)")
      #expect(after.pagesShape == before.pagesShape, "\(drawing), window \(window)")
    }
  }

  @Test(arguments: drawings)
  func anAppsWindowsComeBackExactlyWhicheverTheyAre(drawing: String) {
    let before = workspace(drawing)
    for picked in 1..<(1 << before.count) {
      let hiding = Set(
        before.windows.enumerated().filter { picked >> $0.offset & 1 == 1 }.map(\.element))
      var after = before
      after.sync(eligible: before.windows.filter { !hiding.contains($0) }, hiding: hiding)
      after.sync(eligible: before.windows)
      #expect(after.windows == before.windows, "\(drawing), hiding \(hiding)")
      #expect(after.pagesShape == before.pagesShape, "\(drawing), hiding \(hiding)")
    }
  }

  @Test(arguments: Way.allCases)
  func leavingAgainUndoesComingBack(way: Way) {
    var workspace = workspace("A/B C/D │ E *F")
    let window = WindowID(3)
    way.leave(window, &workspace)
    let without = workspace.pagesShape
    way.comeBack(window, &workspace)
    way.leave(window, &workspace)
    #expect(workspace.pagesShape == without)
  }

  @Test(arguments: Way.allCases)
  func toAPageThatChangedItGoesByItsPlaceInTheList(way: Way) {
    var workspace = Workspace(drawn: "A B │ C D/*E")
    way.leave(WindowID(3), &workspace)
    workspace.remove(WindowID(5))
    way.comeBack(WindowID(3), &workspace)
    #expect(
      workspace.drawnPages.map { $0.flatMap(\.self) }
        == [[1, 2], [3, 4]].map { $0.map { WindowID($0) } })
  }

  @Test func aPageOfItsOwnComesBackBetweenTheOthers() {
    var workspace = Workspace(drawn: "*A B │ C │ D E")
    workspace.hide(WindowID(3))
    workspace.remove(WindowID(2))
    workspace.show(WindowID(3))
    #expect(workspace.drawing == "*A │ C │ D E")
  }

  /// As one dragged back from another display.
  @Test func aWindowPutSomewhereElseForgetsWhereItWas() {
    var workspace = Workspace(drawn: "A *B │ C D")
    workspace.sendAway(WindowID(3))
    workspace.insert(WindowID(3))
    #expect(
      workspace.drawnPages.map { $0.flatMap(\.self) }
        == [[1, 2, 3], [4]].map { $0.map { WindowID($0) } })
  }

  @Test func aTabChangeElsewhereKeepsWhatAWindowChangedHere() {
    var workspace = Workspace(drawn: "A *B/C")
    let before = workspace.drawing
    workspace.insert(WindowID(9))
    workspace.replaceInDepartures(WindowID(8), with: WindowID(9))
    workspace.remove(WindowID(9))
    #expect(workspace.drawing == before)
  }

  @Test func aClosedWindowLeavesNothingBehind() {
    var workspace = Workspace(drawn: "*A B │ C D")
    let others = workspace.layoutStates.pages
    workspace.hide(WindowID(3))
    workspace.remove(WindowID(3))
    workspace.sendAway(WindowID(4))
    workspace.forgetDeparture(of: WindowID(4))
    var never = Workspace(drawn: "*A B")
    never.setPageLimits(others.limits)
    #expect(workspace.layoutStates.pages == never.layoutStates.pages)
  }

  /// erwind forgets a window before it takes it out of the list.
  @Test func aWindowForgottenBeforeItLeavesStillPutsThePageBack() {
    var workspace = Workspace(drawn: "A *B/C")
    let before = workspace.drawing
    workspace.insert(WindowID(9))
    workspace.setFocus(WindowID(2))
    workspace.forgetDeparture(of: WindowID(9))
    workspace.remove(WindowID(9))
    #expect(workspace.drawing == before)
  }

  @Test(arguments: [Way.hidden, .floated])
  func anotherTabTakesThePlaceOfAWindowWithoutASlot(way: Way) {
    var workspace = Workspace(drawn: "A B │ C *D")
    way.leave(WindowID(3), &workspace)
    workspace.replace(WindowID(3), with: WindowID(9))
    way.comeBack(WindowID(9), &workspace)
    #expect(
      workspace.drawnPages == [[[WindowID(1)], [WindowID(2)]], [[WindowID(9)], [WindowID(4)]]])
  }

  @Test func anotherTabTakesThePlaceOfAWindowSentAway() {
    var workspace = Workspace(drawn: "A B │ C *D")
    workspace.sendAway(WindowID(3))
    workspace.replaceInDepartures(WindowID(3), with: WindowID(9))
    workspace.insertReturning(WindowID(9))
    #expect(
      workspace.drawnPages == [[[WindowID(1)], [WindowID(2)]], [[WindowID(9)], [WindowID(4)]]])
  }
}
