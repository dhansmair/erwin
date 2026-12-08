import Testing

@testable import ErwinCore

/// `window focus next|prev|master` with floated windows: window 2 floats between 1 and 3.
@Suite("Workspace: the order focus walks")
struct WorkspaceFocusOrderTests {
  private func floating2(focus: UInt32 = 1, layout: LayoutKind = .tall) -> Workspace {
    var workspace = makeWorkspace(1, 2, 3, focus: focus)
    workspace.float(WindowID(2))
    workspace.layout = layout
    return workspace
  }

  @Test(arguments: [
    (ListTarget.next, UInt32(1), UInt32(2)),
    (.next, 2, 3),
    (.prev, 3, 2),
    (.prev, 2, 1),
    (.next, 3, 1),
  ])
  func focusWalksAFloatingWindowInItsPlace(target: ListTarget, from: UInt32, expected: UInt32) {
    var workspace = floating2()
    workspace.setFocus(WindowID(from))
    #expect(workspace.focus(target, skippingFloating: false) == WindowID(expected))
    #expect(workspace.lastFocused == WindowID(expected))
  }

  @Test func aFloatingWindowFocusedLeavesTheTiledFocusWhereItWas() {
    var workspace = floating2(focus: 1)
    workspace.focus(.next, skippingFloating: false)
    #expect(workspace.focused == WindowID(1))
  }

  @Test func skippingFloatingWalksTheTiledWindowsFromTheLastTiledFocus() {
    var workspace = floating2(focus: 1)
    #expect(workspace.focus(.next, skippingFloating: true) == WindowID(3))
    workspace.setFocus(WindowID(1))
    workspace.setFocus(WindowID(2))
    #expect(workspace.focus(.next, skippingFloating: true) == WindowID(3))
  }

  @Test func aHiddenAppsFloatingWindowIsSkipped() {
    var workspace = floating2(focus: 1)
    workspace.hide(WindowID(2))
    #expect(workspace.focus(.next, skippingFloating: false) == WindowID(3))
  }

  @Test func mainIsTheFirstTiledWindow() {
    var workspace = makeWorkspace(1, 2, 3, focus: 3)
    workspace.float(WindowID(1))
    #expect(workspace.focus(.main, skippingFloating: false) == WindowID(2))
  }

  @Test func withOnlyFloatingWindowsFocusStillWalksThem() {
    var workspace = makeWorkspace(1, 2, focus: 1)
    workspace.float(WindowID(1))
    workspace.float(WindowID(2))
    workspace.setFocus(WindowID(1))
    #expect(workspace.focus(.next, skippingFloating: false) == WindowID(2))
    #expect(workspace.focus(.next, skippingFloating: true) == nil)
  }

  /// In the float layout a window floated by the user is like any other.
  @Test(arguments: [true, false])
  func theFloatLayoutWalksEveryWindowAlike(skippingFloating: Bool) {
    var workspace = floating2(focus: 1, layout: .float)
    #expect(workspace.focus(.next, skippingFloating: skippingFloating) == WindowID(2))
    #expect(workspace.focus(.next, skippingFloating: skippingFloating) == WindowID(3))
  }

  @Test func inTheFloatLayoutMainIsTheFirstWindowFloatedOrNot() {
    var workspace = makeWorkspace(1, 2, 3, focus: 3)
    workspace.float(WindowID(1))
    workspace.layout = .float
    #expect(workspace.focus(.main, skippingFloating: false) == WindowID(1))
  }

  @Test func theWindowFloatedBeforeTheFloatLayoutIsTheOnlyOneFloatingAfterIt() {
    var workspace = floating2(focus: 3, layout: .float)
    workspace.focus(.next, skippingFloating: false)
    workspace.layout = .tall
    #expect(workspace.floating == [WindowID(2)])
    #expect(workspace.windows == ids(1, 3))
  }

  /// The tabs of the window in front, even where `next` and `prev` skip floating windows.
  @Test(arguments: [false, true])
  func theTabsOfAFocusedFloatingGroupAreWalked(skippingFloating: Bool) {
    var workspace = floating2(focus: 1)
    workspace.setFocus(WindowID(2))
    let tabs = [WindowID(2): TabPosition(index: 0, count: 2)]
    #expect(
      workspace.focus(.next, tabs: tabs, skippingFloating: skippingFloating)
        == .tab(1, group: WindowID(2)))
  }

  @Test func withEveryWindowFloatedMainIsTheFirstOfThem() {
    var workspace = makeWorkspace(1, 2, focus: 2)
    workspace.float(WindowID(1))
    workspace.float(WindowID(2))
    #expect(workspace.focus(.main, skippingFloating: false) == WindowID(1))
  }

  @Test func theWindowEnteredPastATabGroupMayFloat() {
    let workspace = floating2(focus: 1)
    #expect(workspace.windowToEnter(.next, from: nil, skippingFloating: false) == WindowID(2))
    #expect(workspace.windowToEnter(.next, from: nil, skippingFloating: true) == WindowID(3))
  }

  @Test(arguments: [
    (ListTarget.next, UInt32(3), true), (.next, 2, false), (.prev, 1, true), (.prev, 2, false),
    (.main, 1, false),
  ])
  func theWalkWrapsFromItsEnds(target: ListTarget, from: UInt32, wraps: Bool) {
    var workspace = floating2()
    workspace.setFocus(WindowID(from))
    #expect(workspace.wraps(target, skippingFloating: false) == wraps)
  }

  @Test func skippingFloatingTheLastTiledWindowWraps() {
    var workspace = makeWorkspace(1, 2, 3, focus: 1)
    workspace.float(WindowID(3))
    workspace.setFocus(WindowID(2))
    #expect(workspace.wraps(.next, skippingFloating: true))
    #expect(!workspace.wraps(.next, skippingFloating: false))
  }

  @Test func aWalkEntersAtTheFirstWindowGoingNextAndTheLastGoingPrev() {
    let workspace = floating2(focus: 2)
    #expect(workspace.entryWindow(.next, skippingFloating: false) == WindowID(1))
    #expect(workspace.entryWindow(.prev, skippingFloating: false) == WindowID(3))
    #expect(workspace.entryWindow(.main, skippingFloating: false) == nil)
  }

  @Test func anEmptyWorkspaceHasNoEntryAndNoWrap() {
    let workspace = Workspace()
    #expect(workspace.entryWindow(.next, skippingFloating: false) == nil)
    #expect(!workspace.wraps(.next, skippingFloating: false))
  }
}
