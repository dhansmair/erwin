import Foundation
import Testing

@testable import ErwinCore

@Suite("Strip layout: free widths and row heights")
struct StripLayoutStateWidthsTests {
  private func setWidth(_ width: Int, of value: UInt32, in workspace: inout Workspace) {
    workspace.update(\.strip) { strip, windows in
      let count = strip.place(of: WindowID(value), in: windows)?.count ?? 1
      strip.resize(
        columnOf: WindowID(value), in: windows.map { TiledWindow($0) }, width: width,
        heights: Array(repeating: 1, count: count))
    }
  }

  /// Wider than half turns half; half or narrower pulls in the next window, at its width.
  @Test(arguments: [
    (600, ColumnChange.resized, "half"), (1000, .resized, "half"),
    (300, .changed, "30%, 1st of 2 in its column"),
  ])
  func shrinkTurnsAWideColumnHalfAndANarrowOnePullsIn(
    width: Int, change: ColumnChange, place: String
  ) {
    var workspace = makeWorkspace(1, 2)
    setWidth(width, of: 1, in: &workspace)
    #expect(workspace.shrink(WindowID(1)) == change)
    #expect(workspace.place(of: WindowID(1))?.description == place)
  }

  /// Narrower than half turns half first; only the next press makes it full.
  @Test func growTurnsANarrowLoneWindowHalfThenFull() {
    var workspace = makeWorkspace(1, 2)
    setWidth(300, of: 1, in: &workspace)
    #expect(workspace.grow(WindowID(1)) == .resized)
    #expect(workspace.place(of: WindowID(1))?.description == "half")
    #expect(workspace.grow(WindowID(1)) == .resized)
    #expect(workspace.place(of: WindowID(1))?.description == "full")
  }

  @Test func growTurnsALoneWindowWiderThanHalfFull() {
    var workspace = makeWorkspace(1, 2)
    setWidth(700, of: 1, in: &workspace)
    #expect(workspace.grow(WindowID(1)) == .resized)
    #expect(workspace.place(of: WindowID(1))?.description == "full")
  }

  /// A narrow column of several windows turns half before it lets one out.
  @Test func growTurnsANarrowColumnHalfBeforeLettingAWindowOut() {
    var workspace = makeWorkspace(1, 2, 3)
    workspace.setColumns([[1, 2]])
    setWidth(300, of: 1, in: &workspace)
    #expect(workspace.grow(WindowID(1)) == .resized)
    #expect(workspace.place(of: WindowID(1))?.description == "half, 1st of 2 in its column")
    #expect(workspace.grow(WindowID(1)) == .changed)
    #expect(workspace.place(of: WindowID(1))?.description == "half")
    #expect(workspace.place(of: WindowID(2))?.description == "half")
  }

  @Test func growLetsTheBottomWindowOutOfAWideColumnAsAHalfOne() {
    var workspace = makeWorkspace(1, 2, 3)
    workspace.setColumns([[1, 2]])
    setWidth(700, of: 1, in: &workspace)
    #expect(workspace.grow(WindowID(1)) == .changed)
    #expect(workspace.place(of: WindowID(1))?.description == "70%")
    #expect(workspace.place(of: WindowID(2))?.description == "half")
  }

  @Test func aWindowKeepsItsColumnsWidthOnAnotherWorkspace() {
    var row = WorkspaceRow()
    row[0].insert(WindowID(1))
    setWidth(400, of: 1, in: &row[0])
    row.move(WindowID(1), to: 2)
    #expect(row[2].place(of: WindowID(1))?.width == 400)
    #expect(row[0].layoutStates.strip == StripLayoutState())
  }

  @Test func aHiddenWindowDoesntComeBackIntoAColumnResizedWithoutIt() {
    var workspace = makeWorkspace(1, 2, 3)
    workspace.setColumns([[1, 2]])
    workspace.hide(WindowID(2))
    setWidth(700, of: 1, in: &workspace)
    workspace.show(WindowID(2))
    #expect(workspace.place(of: WindowID(1))?.description == "70%")
    #expect(workspace.place(of: WindowID(2))?.description == "half")
  }

  /// Windows 5 and 6 hold the ID of the column of 1 to 4, as a hidden window coming back to a
  /// full column does: the packing makes them a column of their own.
  @Test func twoColumnsWithOneIDResizeApart() {
    var workspace = makeWorkspace(1, 2, 3, 4, 5, 6)
    workspace.setColumns([[1, 2, 3, 4, 5, 6]])
    workspace.update(\.strip) { strip, windows in
      strip.resize(
        columnOf: WindowID(5), in: windows.map { TiledWindow($0) }, width: 300, heights: [1, 2])
    }
    #expect(workspace.place(of: WindowID(1))?.width == 500)
    #expect(
      workspace.layoutStates.strip.rowWeights(inColumnOf: WindowID(1), count: 4) == [1, 1, 1, 1])
    workspace.update(\.strip) { strip, windows in
      strip.resize(
        columnOf: WindowID(1), in: windows.map { TiledWindow($0) }, width: 700,
        heights: [2, 1, 1, 1])
    }
    #expect(workspace.place(of: WindowID(5))?.width == 300)
    #expect(workspace.layoutStates.strip.rowWeights(inColumnOf: WindowID(5), count: 2) == [1, 2])
    #expect(workspace.stripColumns.map { $0.map(\.rawValue) } == [[1, 2, 3, 4], [5, 6]])
  }

  @Test func twoColumnsWithOneIDTradeWidthApart() {
    var workspace = makeWorkspace(1, 2, 3, 4, 5, 6)
    workspace.setColumns([[1, 2, 3, 4, 5, 6]])
    workspace.update(\.strip) { strip, windows in
      strip.resize(
        columnOf: WindowID(1), in: windows.map { TiledWindow($0) }, width: 700,
        heights: [1, 1, 1, 1],
        sharingWith: WindowID(5))
    }
    #expect(workspace.place(of: WindowID(1))?.width == 700)
    #expect(workspace.place(of: WindowID(5))?.width == 300)
    #expect(workspace.stripColumns.map { $0.map(\.rawValue) } == [[1, 2, 3, 4], [5, 6]])
  }

  // MARK: - Saving

  @Test func widthsAndHeightsSurviveEncoding() throws {
    var workspace = makeWorkspace(1, 2, 3)
    workspace.setColumns([[2, 3]])
    setWidth(300, of: 1, in: &workspace)
    workspace.update(\.strip) { strip, windows in
      strip.resize(
        columnOf: WindowID(2), in: windows.map { TiledWindow($0) }, width: 650, heights: [2, 1])
    }
    let data = try JSONEncoder().encode(workspace.layoutStates.strip)
    let decoded = try JSONDecoder().decode(StripLayoutState.self, from: data)
    #expect(decoded == workspace.layoutStates.strip)
    #expect(decoded.rowWeights(inColumnOf: WindowID(3), count: 2) == [2, 1])
  }

  @Test func fullColumnsFromBeforeFreeWidthsStayFull() throws {
    let json = """
      {"columns": [{"id": 1, "column": 4}], "full": [4]}
      """
    let decoded = try JSONDecoder().decode(StripLayoutState.self, from: Data(json.utf8))
    #expect(decoded.place(of: WindowID(1), in: ids(1))?.width == StripColumns.viewWidth)
  }

  @Test func aWidthFromAFileIsKeptWithinTheView() throws {
    let json = """
      {"columns": [{"id": 1, "column": 4}], "widths": [{"column": 4, "width": 5000}]}
      """
    let decoded = try JSONDecoder().decode(StripLayoutState.self, from: Data(json.utf8))
    #expect(decoded.place(of: WindowID(1), in: ids(1))?.width == 1000)
  }

  /// Column 7 is held by no window, so it is the next ID a new column gets.
  @Test func aWidthNoWindowHoldsIsForgottenWhenRead() throws {
    let json = """
      {"columns": [{"id": 1, "column": 6}], "widths": [{"column": 7, "width": 300}]}
      """
    var strip = try JSONDecoder().decode(StripLayoutState.self, from: Data(json.utf8))
    let windows = ids(1, 2, 3).map { TiledWindow($0) }
    #expect(strip.shrink(WindowID(2), in: windows) == .changed)
    #expect(
      strip.place(of: WindowID(2), in: windows)?.description == "half, 1st of 2 in its column")
  }
}
