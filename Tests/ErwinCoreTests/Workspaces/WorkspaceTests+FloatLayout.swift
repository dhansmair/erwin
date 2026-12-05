import CoreGraphics
import Testing

@testable import ErwinCore

/// In the float layout every window the layout would place floats, without the `floating` flag,
/// so it parks and comes back as a floated window does and tiles again in another layout.
@Suite("Workspace: the float layout")
struct WorkspaceFloatLayoutTests {
  private let display = DisplayInfo(
    id: 1, key: DisplayKey("display"), frame: CGRect(x: 0, y: 0, width: 1000, height: 600),
    visibleFrame: CGRect(x: 0, y: 0, width: 1000, height: 600))
  private let spot = CGRect(x: 100, y: 80, width: 400, height: 300)

  private func floatWorkspace(_ values: UInt32...) -> Workspace {
    var workspace = Workspace(layout: .float)
    for value in values { workspace.append(WindowID(value)) }
    return workspace
  }

  @Test func everyWindowFloatsWithoutAFlagAndKeepsItsPlaceInTheList() {
    let workspace = floatWorkspace(1, 2, 3)
    #expect(workspace.windows == ids(1, 2, 3))
    #expect(workspace.floating.isEmpty)
    #expect(workspace.shownFloating == ids(1, 2, 3))
    #expect(workspace.placements(on: display, gaps: LayoutGaps()).isEmpty)
  }

  @Test func aHiddenWindowFloatsButIsNotShown() {
    var workspace = floatWorkspace(1, 2, 3)
    workspace.float(WindowID(2))
    workspace.hide(WindowID(3))
    #expect(workspace.shownFloating == ids(1, 2))
    #expect(workspace.floatingMembers == ids(1, 2, 3))
    #expect(workspace.isFloating(WindowID(3)))
  }

  @Test func leavingTheFloatLayoutForgetsWhereAHiddenWindowWasToo() {
    var workspace = floatWorkspace(1, 2)
    workspace.rememberFloatingFrames([Placement(id: WindowID(2), frame: spot)])
    workspace.hide(WindowID(2))
    workspace.layout = .tall
    #expect(workspace.floatingFrame(of: WindowID(2)) == nil)
  }

  @Test func inALayoutThatPlacesWindowsOnlyAFloatedWindowFloats() {
    var workspace = floatWorkspace(1, 2)
    workspace.float(WindowID(2))
    workspace.layout = .tall
    #expect(!workspace.isFloating(WindowID(1)))
    #expect(workspace.shownFloating == ids(2))
  }

  @Test func aWindowComesBackToWhereItWasWhenItsWorkspaceLeft() {
    var workspace = floatWorkspace(1, 2)
    workspace.rememberFloatingFrames([Placement(id: WindowID(1), frame: spot)])
    let placements = workspace.floatingPlacements(on: display, among: [display]) { _ in nil }
    #expect(placements == [Placement(id: WindowID(1), frame: spot)])
  }

  @Test func leavingTheFloatLayoutForgetsWhereItsWindowsWereButNotTheFloatedOnes() {
    var workspace = floatWorkspace(1, 2)
    workspace.float(WindowID(2))
    workspace.rememberFloatingFrames([
      Placement(id: WindowID(1), frame: spot), Placement(id: WindowID(2), frame: spot),
    ])
    workspace.layout = .tall
    workspace.layout = .float
    #expect(workspace.floatingFrame(of: WindowID(1)) == nil)
    #expect(workspace.floatingFrame(of: WindowID(2)) == spot)
  }

  @Test func aWindowThatLeavesForgetsWhereItWas() {
    var workspace = floatWorkspace(1, 2)
    workspace.rememberFloatingFrames([Placement(id: WindowID(1), frame: spot)])
    workspace.remove(WindowID(1))
    workspace.append(WindowID(1))
    #expect(workspace.floatingFrame(of: WindowID(1)) == nil)
  }
}
