import Foundation
import Testing

@testable import ErwinCore

@Suite("Strip layout: columns, shrink and grow")
struct StripLayoutStateTests {
  private func columns(_ workspace: Workspace) -> [[UInt32]] {
    workspace.stripColumns.map { $0.map(\.rawValue) }
  }

  @Test func windowsStartAsHalfColumnsOfTheirOwn() {
    let workspace = makeWorkspace(1, 2)
    #expect(columns(workspace) == [[1], [2]])
    #expect(workspace.place(of: WindowID(1))?.description == "half")
  }

  // MARK: - The ladder

  /// Each press on window 1 of 1 to 5, starting full: what the columns are after it.
  @Test func shrinkWalksDownTheLadderAndGrowWalksBackUp() {
    var workspace = makeWorkspace(1, 2, 3, 4, 5)
    workspace.setColumns(full: [1])
    let ladder: [(columns: [[UInt32]], place: String)] = [
      ([[1], [2], [3], [4], [5]], "half"),
      ([[1, 2], [3], [4], [5]], "half, 1st of 2 in its column"),
      ([[1, 2, 3], [4], [5]], "half, 1st of 3 in its column"),
      ([[1, 2, 3, 4], [5]], "half, 1st of 4 in its column"),
    ]
    for step in ladder {
      #expect(workspace.shrink(WindowID(1)) == .changed)
      #expect(columns(workspace) == step.columns)
      #expect(workspace.place(of: WindowID(1))?.description == step.place)
    }
    for step in ladder.reversed().dropFirst() {
      #expect(workspace.grow(WindowID(1)) == .changed)
      #expect(columns(workspace) == step.columns)
    }
    #expect(workspace.grow(WindowID(1)) == .changed)
    #expect(workspace.place(of: WindowID(1))?.description == "full")
  }

  @Test func growOnAFullColumnIsRefused() {
    var workspace = makeWorkspace(1, 2)
    workspace.setColumns(full: [1])
    #expect(workspace.grow(WindowID(1)) == .alreadyFull)
  }

  @Test func shrinkInTheLastColumnHasNothingToPullIn() {
    var workspace = makeWorkspace(1, 2)
    #expect(workspace.shrink(WindowID(2)) == .nothingToPullIn)
    #expect(columns(workspace) == [[1], [2]])
  }

  @Test func aColumnHoldsAtMostFourWindows() {
    var workspace = makeWorkspace(1, 2, 3, 4, 5)
    workspace.setColumns([[1, 2, 3, 4]])
    #expect(workspace.shrink(WindowID(2)) == .columnFull)
    #expect(columns(workspace) == [[1, 2, 3, 4], [5]])
  }

  @Test func shrinkPullsInOnlyTheTopWindowOfTheNextColumn() {
    var workspace = makeWorkspace(1, 2, 3, 4)
    workspace.setColumns([[2, 3, 4]])
    workspace.shrink(WindowID(1))
    #expect(columns(workspace) == [[1, 2], [3, 4]])
  }

  @Test func aFullWindowPulledInTurnsHalf() {
    var workspace = makeWorkspace(1, 2, 3)
    workspace.setColumns(full: [2])
    workspace.shrink(WindowID(1))
    #expect(columns(workspace) == [[1, 2], [3]])
    #expect(workspace.place(of: WindowID(2))?.isFull == false)
    workspace.grow(WindowID(1))
    #expect(workspace.place(of: WindowID(2))?.description == "half", "its old width is forgotten")
  }

  @Test func anyWindowOfAColumnShrinksAndGrowsIt() {
    var workspace = makeWorkspace(1, 2, 3, 4)
    workspace.setColumns([[1, 2]])
    workspace.shrink(WindowID(2))
    #expect(columns(workspace) == [[1, 2, 3], [4]])
    #expect(workspace.place(of: WindowID(2))?.description == "half, 2nd of 3 in its column")
  }

  @Test func growLetsTheBottomWindowOutEvenWhenItIsTheFocusedOne() {
    var workspace = makeWorkspace(1, 2, 3)
    workspace.setColumns([[1, 2]])
    #expect(workspace.grow(WindowID(2)) == .changed)
    #expect(columns(workspace) == [[1], [2], [3]])
  }

  @Test func shrinkAndGrowNeedAWindowInTheList() {
    var workspace = makeWorkspace(1)
    #expect(workspace.shrink(WindowID(9)) == .notInList)
    #expect(workspace.grow(WindowID(9)) == .notInList)
  }

  // MARK: - Parts of a column apart

  /// Put inside a column in another layout, a window splits it in two.
  @Test func shrinkPullsInOneWindowEvenWithTheRestOfASplitColumnAfterIt() {
    var workspace = makeWorkspace(1, 2, 3, 4, 5, focus: 1)
    workspace.setColumns([[1, 2, 3, 4]])
    workspace.layout = .full
    workspace.insert(WindowID(9))
    workspace.layout = .strip
    #expect(columns(workspace) == [[1], [9], [2, 3, 4], [5]])
    workspace.shrink(WindowID(1))
    #expect(columns(workspace) == [[1, 9], [2, 3, 4], [5]])
  }

  @Test func aWindowDraggedOutOfAColumnIsNotPulledBackWithAnother() {
    var workspace = makeWorkspace(1, 2, 3, 4, focus: 1)
    workspace.layout = .strip
    workspace.setColumns([[1, 2]])
    workspace.move(WindowID(2), to: ListPlace(index: 3))
    #expect(columns(workspace) == [[1], [3], [4], [2]])
    workspace.shrink(WindowID(1))
    workspace.shrink(WindowID(1))
    #expect(columns(workspace) == [[1, 3, 4], [2]])
  }

  @Test func aHiddenWindowLeftApartByGrowIsNotPulledBackWithAnother() {
    var workspace = makeWorkspace(1, 2, 3)
    workspace.setColumns([[1, 2, 3]])
    workspace.hide(WindowID(3))
    workspace.grow(WindowID(1))
    workspace.show(WindowID(3))
    #expect(columns(workspace) == [[1], [2], [3]])
    workspace.shrink(WindowID(1))
    #expect(columns(workspace) == [[1, 2], [3]])
  }

  @Test func aHiddenWindowComingBackToAFullColumnStartsTheNextOne() {
    var workspace = makeWorkspace(1, 2, 3, 4, 5)
    workspace.setColumns([[1, 2]])
    workspace.hide(WindowID(2))
    for _ in 0..<3 { workspace.shrink(WindowID(1)) }
    workspace.show(WindowID(2))
    #expect(columns(workspace) == [[1, 2, 3, 4], [5]])
  }

  // MARK: - Windows leaving and arriving

  @Test func aWindowThatLeavesMakesItsColumnShorter() {
    var workspace = makeWorkspace(1, 2, 3, 4)
    workspace.setColumns([[1, 2, 3]])
    workspace.remove(WindowID(1))
    #expect(columns(workspace) == [[2, 3], [4]])
  }

  @Test func aWindowThatLeavesAndComesBackStartsHalf() {
    var workspace = makeWorkspace(1, 2)
    workspace.setColumns(full: [2])
    workspace.remove(WindowID(2))
    workspace.insert(WindowID(2))
    #expect(workspace.place(of: WindowID(2))?.description == "half")
    #expect(workspace.layoutStates.strip == StripLayoutState())
  }

  /// Floating or minimizing a window takes it out of tiling through `sync`, not `remove`.
  @Test func aWindowThatStopsTilingLeavesItsColumn() {
    var workspace = makeWorkspace(1, 2, 3)
    workspace.setColumns([[1, 2]])
    workspace.sync(eligible: ids(2, 3))
    #expect(columns(workspace) == [[2], [3]])
  }

  @Test func aFullWindowStaysFullOnAnotherWorkspace() {
    var row = WorkspaceRow()
    row[0].insert(WindowID(1))
    row[0].setColumns(full: [1])
    row.move(WindowID(1), to: 2)
    #expect(row[2].place(of: WindowID(1))?.isFull == true)
    #expect(row[0].layoutStates.strip == StripLayoutState())
  }

  @Test func aWindowOfAColumnArrivesHalfAndLeavesTheRestBehind() {
    var row = WorkspaceRow()
    row[0] = makeWorkspace(1, 2, 3)
    row[0].setColumns([[1, 2, 3]])
    row.move(WindowID(1), to: 2)
    #expect(row[2].place(of: WindowID(1))?.description == "half")
    #expect(columns(row[0]) == [[2, 3]])
  }

  // MARK: - Saving

  @Test func theColumnsSurviveEncoding() throws {
    var workspace = makeWorkspace(1, 2, 3, 4)
    workspace.setColumns([[2, 3]], full: [1])
    let data = try JSONEncoder().encode(workspace.layoutStates.strip)
    let decoded = try JSONDecoder().decode(StripLayoutState.self, from: data)
    #expect(decoded == workspace.layoutStates.strip)
  }

  @Test func sizesFromBeforeColumnsKeepFullWindowsAndForgetQuarters() throws {
    let json = """
      {"sizes": [{"id": 1, "size": "full"}, {"id": 2, "size": "quarter"},
                 {"id": 3, "size": "quarter"}]}
      """
    let decoded = try JSONDecoder().decode(StripLayoutState.self, from: Data(json.utf8))
    #expect(decoded == StripLayoutState(columns: [], full: [WindowID(1)]))
  }
}
