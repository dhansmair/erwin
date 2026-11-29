import CoreGraphics
import Testing

@testable import ErwinCore

/// Another window takes a member's place, as the tab shown in a tab group does.
@Suite("Workspace: a member replaced")
struct WorkspaceReplaceTests {
  @Test func theNewWindowTakesTheSlot() {
    var workspace = makeWorkspace(1, 2, 3, focus: 1)
    let replaced = workspace.replace(WindowID(2), with: WindowID(9))
    #expect(replaced)
    #expect(workspace.windows == ids(1, 9, 3))
    #expect(workspace.members == ids(1, 9, 3))
    #expect(!workspace.holds(WindowID(2)))
  }

  @Test func theFocusMovesWithIt() {
    var workspace = makeWorkspace(1, 2, 3, focus: 2)
    workspace.replace(WindowID(2), with: WindowID(9))
    #expect(workspace.focused == WindowID(9))
  }

  @Test func aFloatingMemberStaysFloatingWhereItFloats() {
    var workspace = makeWorkspace(1, 2)
    workspace.float(WindowID(2))
    let frame = CGRect(x: 10, y: 20, width: 300, height: 200)
    workspace.rememberFloatingFrames([Placement(id: WindowID(2), frame: frame)])
    workspace.setFocus(WindowID(2))
    workspace.replace(WindowID(2), with: WindowID(9))
    #expect(workspace.floating == [WindowID(9)])
    #expect(workspace.floatingFrame(of: WindowID(9)) == frame)
    #expect(workspace.floatingFrame(of: WindowID(2)) == nil)
    #expect(workspace.lastFocused == WindowID(9))
  }

  @Test func aHiddenMemberStaysHidden() {
    var workspace = makeWorkspace(1, 2, 3)
    workspace.hide(WindowID(2))
    workspace.replace(WindowID(2), with: WindowID(9))
    #expect(workspace.hidden == [WindowID(9)])
    #expect(workspace.windows == ids(1, 3))
  }

  @Test func theStripSizeGoesWithIt() {
    var workspace = makeWorkspace(1, 2)
    workspace.layoutStates.strip.setSize(.full, of: WindowID(2))
    workspace.replace(WindowID(2), with: WindowID(9))
    #expect(workspace.layoutStates.strip.size(of: WindowID(9)) == .full)
    #expect(workspace.layoutStates.strip.sizes[WindowID(2)] == nil)
  }

  @Test func theViewStartsAtItIfItStartedAtTheOldOne() {
    var workspace = makeWorkspace(1, 2, 3)
    workspace.firstVisible = WindowID(2)
    workspace.replace(WindowID(2), with: WindowID(9))
    #expect(workspace.firstVisible == WindowID(9))
  }

  @Test(arguments: [(old: UInt32(7), new: UInt32(9)), (old: 2, new: 3)])
  func noChangeUnlessTheOldWindowIsAMemberAndTheNewOneIsNot(old: UInt32, new: UInt32) {
    var workspace = makeWorkspace(1, 2, 3, focus: 1)
    let before = workspace
    let replaced = workspace.replace(WindowID(old), with: WindowID(new))
    #expect(!replaced)
    #expect(workspace == before)
  }
}
