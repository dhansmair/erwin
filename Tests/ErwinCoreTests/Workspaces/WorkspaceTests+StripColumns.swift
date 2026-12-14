import CoreGraphics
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

  /// A mouse drag comes step by step: the first step must not forget the limit the next one
  /// reaches, or the divider passes the window's minimum width and the columns overflow.
  @Test func aDividerDragStopsAtALearnedMinWidthStepAfterStep() {
    var workspace = makeWorkspace(1, 2, focus: 2)
    workspace.layout = .strip
    let area = CGRect(x: 0, y: 0, width: 1000, height: 600)
    let gaps = LayoutGaps()
    _ = workspace.learnWidth(
      of: WindowID(1), asked: CGRect(x: 0, y: 0, width: 400, height: 600),
      landed: CGRect(x: 0, y: 0, width: 450, height: 600), in: area, gaps: gaps)
    for left in [460, 300] as [CGFloat] {
      workspace.resize(
        WindowID(2), to: CGRect(x: left, y: 0, width: 1000 - left, height: 600), in: area,
        gaps: gaps)
    }
    #expect(workspace.arrangement(in: area, gaps: gaps).map(\.frame.width) == [450, 550])
  }

  /// Window 1 asked for `asked` thousandths took 370, on an area where a thousandth is a point.
  private func heldTo370(_ workspace: inout Workspace, asked: CGFloat) {
    let area = CGRect(x: 0, y: 0, width: 1000, height: 600)
    _ = workspace.learnWidth(
      of: WindowID(1), asked: CGRect(x: 0, y: 0, width: asked, height: 600),
      landed: CGRect(x: 0, y: 0, width: 370, height: 600), in: area, gaps: LayoutGaps())
  }

  /// The column is set full, but its window holds it narrower than half: turning it half would
  /// change nothing on screen, so shrink pulls in the next window at once.
  @Test func shrinkOnAColumnItsWindowHoldsNarrowPullsInTheNextWindow() {
    var workspace = makeWorkspace(1, 2, 3)
    workspace.layout = .strip
    workspace.setColumns(full: [1])
    heldTo370(&workspace, asked: 1000)
    #expect(workspace.shrink(WindowID(1)) == .changed)
    #expect(workspace.place(of: WindowID(1))?.description == "37%, 1st of 2 in its column")
  }

  /// Alone in its column and held narrower, the window gets no wider whatever the column is set
  /// to: grow is refused, and nothing moves.
  @Test(arguments: [[1], []] as [[UInt32]])
  func growOnAWindowAtItsWidestIsRefused(full: [UInt32]) {
    var workspace = makeWorkspace(1, 2)
    workspace.layout = .strip
    workspace.setColumns(full: full)
    heldTo370(&workspace, asked: full.isEmpty ? 500 : 1000)
    let before = workspace.layoutStates
    #expect(workspace.grow(WindowID(1)) == .alreadyFull)
    #expect(workspace.layoutStates == before)
  }

  /// A window held narrower than half shares a half column: grow lets the bottom window out, as
  /// it would without the limit, instead of turning the column half again at every press.
  @Test func growLetsTheBottomWindowOutOfAColumnItsWindowHoldsNarrow() {
    var workspace = makeWorkspace(1, 2, 3)
    workspace.layout = .strip
    workspace.setColumns([[1, 2]])
    heldTo370(&workspace, asked: 500)
    #expect(workspace.grow(WindowID(1)) == .changed)
    #expect(workspace.stripColumns == [[WindowID(1)], [WindowID(2)], [WindowID(3)]])
  }
}
