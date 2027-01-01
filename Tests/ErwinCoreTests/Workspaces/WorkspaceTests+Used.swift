import Testing

@testable import ErwinCore

/// The order a workspace's windows had the focus in.
@Suite("Workspace: the order of use")
struct WorkspaceUsedTests {
  @Test func theLastWindowUsedComesFirst() {
    var workspace = makeWorkspace(1, 2, 3, focus: 1)
    workspace.setFocus(WindowID(3))
    workspace.setFocus(WindowID(1))
    #expect(workspace.used == ids(1, 3))
  }

  @Test func aFloatingWindowComesBeforeTheTiledOneThatHasTheFocus() {
    var workspace = makeWorkspace(1, 2, focus: 1)
    workspace.float(WindowID(2))
    workspace.setFocus(WindowID(2))
    #expect(workspace.used == ids(2, 1))
    #expect(workspace.focused == WindowID(1))
    #expect(workspace.focusedFloating == WindowID(2))
  }

  /// The floating window in use stays so when the tiled one behind it goes.
  @Test func theWindowThatTakesOverTakesTheSamePlaceInTheOrder() {
    var workspace = makeWorkspace(1, 2, 3, focus: 1)
    workspace.float(WindowID(3))
    workspace.setFocus(WindowID(3))
    workspace.remove(WindowID(1))
    #expect(workspace.used == ids(3, 2))
  }

  @Test func aWindowThatLeavesOrIsHiddenIsForgotten() {
    var workspace = makeWorkspace(1, 2, 3, focus: 3)
    workspace.setFocus(WindowID(2))
    workspace.setFocus(WindowID(1))
    workspace.remove(WindowID(2))
    workspace.hide(WindowID(3))
    #expect(workspace.used == ids(1))
  }

  @Test func aTabThatTakesAWindowsPlaceTakesItInTheOrderToo() {
    var workspace = makeWorkspace(1, 2, focus: 2)
    workspace.setFocus(WindowID(1))
    workspace.replace(WindowID(2), with: WindowID(9))
    #expect(workspace.used == ids(1, 9))
  }
}
