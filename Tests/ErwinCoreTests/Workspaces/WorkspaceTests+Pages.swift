import Testing

@testable import ErwinCore

/// The shape of the pages follows the workspace's list, wherever a window takes a slot or gives
/// one up.
@Suite("Workspace: pages")
struct WorkspacePagesTests {
  /// Windows 1 to `count`, opened one after the other.
  private func workspace(_ count: Int, layout: LayoutKind = .pages) -> Workspace {
    var workspace = Workspace(layout: layout)
    for windowID in windowIDs(count: count) {
      workspace.insert(windowID)
      workspace.setFocus(windowID)
    }
    return workspace
  }

  private func picture(_ workspace: Workspace) -> [[[UInt32]]] {
    Pages(workspace.windows, shape: workspace.layoutStates.pages.shape).pages.map {
      $0.columns.map { $0.rows.map(\.window.rawValue) }
    }
  }

  @Test func windowsThatOpenFillPages() {
    #expect(picture(workspace(5)) == [[[1, 2], [3, 4]], [[5]]])
  }

  @Test func aWindowOpenedOnAFullPageGoesAfterThePage() {
    var workspace = workspace(5)
    workspace.setFocus(WindowID(2))
    workspace.insert(WindowID(9))
    #expect(workspace.windows == ids(1, 2, 3, 4, 9, 5))
    #expect(picture(workspace) == [[[1, 2], [3, 4]], [[9]], [[5]]])
  }

  @Test func newWindowsThatFillThePageOfTheFocusedOneLeaveItAtThat() {
    var workspace = workspace(3)
    workspace.setFocus(WindowID(1))
    workspace.sync(eligible: ids(1, 2, 3, 4, 5))
    #expect(picture(workspace) == [[[1, 4], [2, 3]], [[5]]])
  }

  @Test func severalNewWindowsFillPagesInTheirOrder() {
    var workspace = workspace(3)
    workspace.sync(eligible: ids(1, 2, 3, 4, 5, 6))
    #expect(picture(workspace) == [[[1, 2], [3, 4]], [[5], [6]]])
  }

  @Test(arguments: [LayoutKind.tall, .pages, .float])
  func aHiddenWindowHasNoPlaceUntilItIsShown(layout: LayoutKind) {
    var workspace = workspace(3, layout: layout)
    workspace.hide(WindowID(2))
    #expect(picture(workspace) == [[[1], [3]]])
    workspace.show(WindowID(2))
    #expect(workspace.layoutStates.pages.shape.count == 3)
    #expect(workspace.windows == ids(1, 2, 3))
  }

  @Test func aFloatingWindowHasNoPlaceUntilItIsTiled() {
    var workspace = workspace(3)
    workspace.float(WindowID(3))
    #expect(picture(workspace) == [[[1], [2]]])
    workspace.hide(WindowID(3))
    workspace.show(WindowID(3))
    #expect(picture(workspace) == [[[1], [2]]], "shown again, it still floats")
    workspace.tile(WindowID(3))
    #expect(picture(workspace) == [[[1], [2, 3]]])
  }

  @Test func aHiddenWindowThatClosesTakesNoPlaceWithIt() {
    var workspace = workspace(4)
    workspace.hide(WindowID(2))
    workspace.remove(WindowID(2))
    #expect(workspace.layoutStates.pages.shape.count == 3)
  }

  @Test func aWindowSentAwayGivesUpItsPlaceAndComesBackToItsPlaceInTheList() {
    var workspace = workspace(3)
    workspace.sendAway(WindowID(2))
    workspace.insertReturning(WindowID(2))
    #expect(workspace.windows == ids(1, 2, 3))
    #expect(workspace.layoutStates.pages.shape.count == 3)
  }

  @Test func aSwapLeavesThePlacesOverAPagesEdgeToo() {
    var workspace = workspace(5)
    workspace.swap(.prev)
    #expect(picture(workspace) == [[[1, 2], [3, 5]], [[4]]])
  }

  @Test func anotherLayoutsWindowsFillPagesAsIfOpenedOneByOne() {
    var workspace = workspace(1, layout: .tall)
    for raw in 2...6 as ClosedRange<UInt32> { workspace.insert(WindowID(raw)) }
    workspace.layout = .pages
    #expect(workspace.windows == ids(1, 6, 5, 4, 3, 2))
    #expect(picture(workspace) == [[[1, 6], [5, 4]], [[3], [2]]])
  }

  @Test func theViewFollowsTheFocusFromPageToPage() {
    var workspace = workspace(5)
    #expect(workspace.view == .start(WindowID(5)))
    workspace.setFocus(WindowID(3))
    #expect(workspace.view == .start(WindowID(1)))
    workspace.scroll(to: .start(WindowID(5)))
    #expect(workspace.focused == WindowID(5))
  }
}
