import Testing

@testable import ErwinCore

/// The strip's columns as the list changes: they belong to the slots, and a window joining the
/// list never lands inside one.
@Suite("Workspace: the strip's columns as the list changes")
struct WorkspaceStripColumnsTests {
  /// Windows 1 to 5 in the strip, 1, 2 and 3 sharing a column, `focus` focused.
  private func strip(focus: UInt32) -> Workspace {
    var workspace = makeWorkspace(1, 2, 3, 4, 5, focus: focus)
    workspace.layout = .strip
    workspace.setColumns([[1, 2, 3]])
    return workspace
  }

  @Test func aSwapMovesTheWindowsThroughTheColumns() {
    var workspace = strip(focus: 1)
    workspace.swapSlots(0, 3)
    #expect(workspace.windows == ids(4, 2, 3, 1, 5))
    #expect(workspace.stripColumns == [ids(4, 2, 3), ids(1), ids(5)])
  }

  @Test func aSwapWithinAColumnLeavesItAsItWas() {
    var workspace = strip(focus: 2)
    workspace.swap(.next)
    #expect(workspace.stripColumns == [ids(1, 3, 2), ids(4), ids(5)])
  }

  @Test func aFullColumnStaysWhereItIs() {
    var workspace = makeWorkspace(1, 2, focus: 1)
    workspace.layout = .strip
    workspace.setColumns(full: [1])
    workspace.swap(.next)
    #expect(workspace.place(of: WindowID(2))?.width == StripColumns.viewWidth)
    #expect(workspace.place(of: WindowID(1))?.width == StripColumns.halfWidth)
  }

  @Test(arguments: [1, 2, 3] as [UInt32])
  func aNewWindowLandsAfterTheFocusedColumn(focus: UInt32) {
    var workspace = strip(focus: focus)
    workspace.insert(WindowID(9))
    #expect(workspace.windows == ids(1, 2, 3, 9, 4, 5))
    #expect(workspace.stripColumns == [ids(1, 2, 3), ids(9), ids(4), ids(5)])
  }

  /// At the start, or an app opening several windows at once.
  @Test func windowsArrivingTogetherLandAfterTheColumnInTheirOrder() {
    var workspace = strip(focus: 1)
    workspace.sync(eligible: ids(1, 2, 3, 4, 5, 9, 10))
    #expect(workspace.windows == ids(1, 2, 3, 9, 10, 4, 5))
  }

  @Test func aWindowDroppedInsideAColumnLandsAfterIt() {
    var workspace = strip(focus: 4)
    workspace.insert(WindowID(9), before: WindowID(2))
    #expect(workspace.windows == ids(1, 2, 3, 9, 4, 5))
  }

  @Test func aWindowComingBackInsideAColumnLandsAfterIt() {
    var workspace = makeWorkspace(1, 2, 3, 4, focus: 2)
    workspace.layout = .strip
    workspace.sendAway(WindowID(2))
    workspace.setColumns([[1, 3]])
    workspace.insertReturning(WindowID(2))
    #expect(workspace.windows == ids(1, 3, 2, 4))
  }

  /// One arriving late after a restart, before the window it was saved before.
  @Test func aWindowThatBelongsToTheColumnGoesBackIntoIt() {
    var workspace = strip(focus: 1)
    let saved = workspace.layoutStates
    workspace.remove(WindowID(2))
    workspace.layoutStates = saved
    workspace.insert(WindowID(2), before: WindowID(3))
    #expect(workspace.stripColumns == [ids(1, 2, 3), ids(4), ids(5)])
  }

  @Test func otherLayoutsPutTheNewWindowRightAfterTheFocusedOne() {
    var workspace = strip(focus: 1)
    workspace.layout = .full
    workspace.insert(WindowID(9))
    #expect(workspace.windows == ids(1, 9, 2, 3, 4, 5))
  }
}
