import Testing

@testable import TylerCore

/// `window focus next-tab` and `prev-tab`: window 2 is a tab group, focused.
@Suite("Workspace: focus through tabs")
struct WorkspaceTabsTests {
  @Test(arguments: [
    (TabTarget.next, TabPosition(index: 0, count: 3), 1),
    (.next, TabPosition(index: 1, count: 3), 2),
    (.prev, TabPosition(index: 2, count: 3), 1),
    (.prev, TabPosition(index: 1, count: 3), 0),
  ])
  func aTabBesideTheShownOneIsSelected(target: TabTarget, shown: TabPosition, tab: Int) {
    var workspace = makeWorkspace(1, 2, 3, focus: 2)
    #expect(workspace.focus(target, shown: shown) == .tab(tab, group: WindowID(2)))
    #expect(workspace.focused == WindowID(2))
  }

  @Test(arguments: [
    (TabTarget.next, TabPosition?(TabPosition(index: 2, count: 3)), UInt32(3)),
    (.prev, TabPosition(index: 0, count: 3), 1),
    (.next, nil, 3),
    (.prev, nil, 1),
  ])
  func pastTheLastOrFirstTabOrWithoutTabsTheFocusMovesAlongTheList(
    target: TabTarget, shown: TabPosition?, expected: UInt32
  ) {
    var workspace = makeWorkspace(1, 2, 3, focus: 2)
    #expect(workspace.focus(target, shown: shown) == .window(WindowID(expected)))
    #expect(workspace.focused == WindowID(expected))
  }

  @Test func pastTheListsLastWindowTheFocusWrapsToTheFirst() {
    var workspace = makeWorkspace(1, 2, 3, focus: 3)
    #expect(workspace.focus(.next, shown: TabPosition(index: 1, count: 2)) == .window(WindowID(1)))
  }

  @Test func withOneWindowPastItsLastTabTheFocusStaysOnIt() {
    var workspace = makeWorkspace(2, focus: 2)
    #expect(workspace.focus(.next, shown: TabPosition(index: 1, count: 2)) == .window(WindowID(2)))
  }

  @Test func anEmptyWorkspaceHasNowhereToGo() {
    var workspace = Workspace()
    #expect(workspace.focus(.next, shown: nil) == nil)
  }
}
