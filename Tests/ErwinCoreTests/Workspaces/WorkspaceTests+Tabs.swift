import Testing

@testable import ErwinCore

/// `window focus next-tab` and `prev-tab`: window 2 is a tab group of three, focused.
@Suite("Workspace: focus through tabs")
struct WorkspaceTabsTests {
  private static func shown(_ index: Int, count: Int = 3) -> TabPosition {
    TabPosition(index: index, count: count)
  }

  @Test(arguments: [
    (TabTarget.next, 0, 1),
    (.next, 1, 2),
    (.prev, 2, 1),
    (.prev, 1, 0),
  ])
  func aTabBesideTheShownOneIsSelected(target: TabTarget, shown: Int, tab: Int) {
    var workspace = makeWorkspace(1, 2, 3, focus: 2)
    let tabs = [WindowID(2): Self.shown(shown)]
    #expect(
      workspace.focus(target, tabs: tabs, skippingFloating: false) == .tab(tab, group: WindowID(2)))
    #expect(workspace.focused == WindowID(2))
  }

  @Test(arguments: [
    (TabTarget.next, TabPosition?(shown(2)), UInt32(3)),
    (.prev, shown(0), 1),
    (.next, nil, 3),
    (.prev, nil, 1),
  ])
  func pastTheLastOrFirstTabOrWithoutTabsTheFocusMovesAlongTheList(
    target: TabTarget, shown: TabPosition?, expected: UInt32
  ) {
    var workspace = makeWorkspace(1, 2, 3, focus: 2)
    let tabs = shown.map { [WindowID(2): $0] } ?? [:]
    #expect(
      workspace.focus(target, tabs: tabs, skippingFloating: false)
        == .window(WindowID(expected), tab: nil))
    #expect(workspace.focused == WindowID(expected))
  }

  /// So that `prev-tab` goes back to where `next-tab` came from.
  @Test(arguments: [(TabTarget.next, 0), (.prev, 3)])
  func aGroupMovedIntoShowsItsFirstOrLastTab(target: TabTarget, tab: Int) {
    var workspace = makeWorkspace(1, 2, 3, focus: 2)
    let neighbour = WindowID(target == .next ? 3 : 1)
    let tabs = [neighbour: Self.shown(2, count: 4)]
    #expect(
      workspace.focus(target, tabs: tabs, skippingFloating: false) == .window(neighbour, tab: tab))
  }

  @Test func aGroupMovedIntoAlreadyOnThatTabSelectsNothing() {
    var workspace = makeWorkspace(1, 2, 3, focus: 2)
    let tabs = [WindowID(3): Self.shown(0)]
    #expect(
      workspace.focus(.next, tabs: tabs, skippingFloating: false) == .window(WindowID(3), tab: nil))
  }

  @Test func pastTheListsLastWindowTheFocusWrapsToTheFirst() {
    var workspace = makeWorkspace(1, 2, 3, focus: 3)
    #expect(
      workspace.focus(.next, tabs: [:], skippingFloating: false) == .window(WindowID(1), tab: nil))
  }

  @Test func withOneGroupPastItsLastTabItsFirstIsShown() {
    var workspace = makeWorkspace(2, focus: 2)
    let tabs = [WindowID(2): Self.shown(2)]
    #expect(
      workspace.focus(.next, tabs: tabs, skippingFloating: false) == .window(WindowID(2), tab: 0))
  }

  @Test(arguments: [
    (TabTarget.next, TabPosition?(shown(2)), UInt32?(3)),
    (.prev, shown(0), 1),
    (.next, nil, 3),
    (.prev, nil, 1),
    (.next, shown(1), nil),
    (.prev, shown(1), nil),
  ])
  func theWindowEnteredIsReadOnlyWhenTheFocusLeavesTheGroup(
    target: TabTarget, shown: TabPosition?, entered: UInt32?
  ) {
    let workspace = makeWorkspace(1, 2, 3, focus: 2)
    #expect(
      workspace.windowToEnter(target, from: shown, skippingFloating: false)
        == entered.map(WindowID.init))
  }

  @Test func anEmptyWorkspaceHasNowhereToGo() {
    var workspace = Workspace()
    #expect(workspace.focus(.next, tabs: [:], skippingFloating: false) == nil)
  }
}
