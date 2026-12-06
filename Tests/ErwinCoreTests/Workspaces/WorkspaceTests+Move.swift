import CoreGraphics
import Testing

@testable import ErwinCore

/// A window moved here from another workspace: a tiled one goes in after the focused window, a
/// floating one last, still floating, with where it floats.
@Suite("Workspace: a window moved from another workspace")
struct WorkspaceMoveTests {
  @Test func aTiledWindowGoesInAfterTheFocusedOneAndIsFocused() {
    var target = makeWorkspace(3, 4, focus: 3)
    target.receive(WindowID(1), from: makeWorkspace(1, 2))
    #expect(target.windows == ids(3, 1, 4))
    #expect(target.focused == WindowID(1))
  }

  @Test func aFloatingWindowGoesLastStillFloatingWithWhereItFloats() {
    var source = makeWorkspace(1, 2)
    source.float(WindowID(2))
    let frame = CGRect(x: 100, y: 80, width: 400, height: 300)
    source.rememberFloatingFrames([Placement(id: WindowID(2), frame: frame)])
    var target = makeWorkspace(3, 4, focus: 3)
    target.receive(WindowID(2), from: source)
    #expect(target.members == ids(3, 4, 2))
    #expect(target.windows == ids(3, 4))
    #expect(target.floating == [WindowID(2)])
    #expect(target.floatingFrame(of: WindowID(2)) == frame)
    #expect(target.focused == WindowID(3), "the tiled focus stays")
    #expect(target.lastFocused == WindowID(2))
  }

  @Test func aFloatingWindowKeepsItsStripSizeForWhenItIsTiledAgain() {
    var source = makeWorkspace(1, 2)
    source.layoutStates.strip.setSize(.full, of: WindowID(2))
    source.float(WindowID(2))
    var target = makeWorkspace(3)
    target.receive(WindowID(2), from: source)
    target.tile(WindowID(2))
    #expect(target.layoutStates.strip.size(of: WindowID(2)) == .full)
  }
}
