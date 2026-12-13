import Testing

@testable import ErwinCore

@Suite("GestureBindings")
struct GestureBindingsTests {
  private static func binding(_ name: String) -> GestureBinding {
    guard let binding = GestureBinding(rawValue: name) else {
      Issue.record("no binding \(name)")
      return .swipe3
    }
    return binding
  }

  private static func gesture(_ fingers: Int, _ direction: SwipeGesture.Direction) -> SwipeGesture {
    SwipeGesture(fingers: fingers, direction: direction)
  }

  @Test func byDefaultThreeFingersSwitchAndScrollAndTheOverviewHasNone() {
    let bindings = GestureBindings()
    #expect(bindings[.workspaces] == [.swipe3])
    #expect(bindings[.scroll] == [.swipe3])
    #expect(bindings[.overview].isEmpty)
  }

  @Test func onTheHorizontalAxisSwitchingAndScrollingShareTheSidewaysSwipe() {
    let actions = GestureBindings().actions(for: Self.gesture(3, .horizontal), on: .horizontal)
    #expect(actions == [.workspaces, .scroll])
  }

  @Test func onTheVerticalAxisSwitchingTakesTheSwipeUpAndDown() {
    let bindings = GestureBindings()
    #expect(bindings.actions(for: Self.gesture(3, .vertical), on: .vertical) == [.workspaces])
    #expect(bindings.actions(for: Self.gesture(3, .horizontal), on: .vertical) == [.scroll])
  }

  @Test func anActionTakesEveryGestureInItsList() {
    let bindings = GestureBindings(
      overview: [Self.binding("swipe-4"), Self.binding("swipe-3-horizontal")])
    #expect(
      bindings.gestures(of: .overview, on: .vertical)
        == [Self.gesture(4, .vertical), Self.gesture(3, .horizontal)])
  }

  @Test func aGestureListedTwiceIsKeptOnce() {
    let bindings = GestureBindings(workspaces: [.swipe3, .swipe3])
    #expect(bindings[.workspaces] == [.swipe3])
  }

  @Test func anEmptyListTurnsTheActionOff() {
    let bindings = GestureBindings(workspaces: [])
    #expect(bindings.actions(for: Self.gesture(3, .horizontal), on: .horizontal) == [.scroll])
  }

  @Test func theFingerCountsAreThoseOfTheActionsAsked() {
    let bindings = GestureBindings(overview: [Self.binding("swipe-4")])
    #expect(bindings.fingers() == [3, 4])
    #expect(bindings.fingers(of: [.workspaces, .scroll]) == [3])
  }

  @Test(arguments: [
    // The overview's binding, the axis: the action it clashes with, if any.
    ("swipe-3", WorkspaceAxis.vertical, GestureAction?.some(.workspaces)),
    ("swipe-3", .horizontal, nil),
    ("swipe-3-horizontal", .horizontal, .workspaces),
    ("swipe-3-horizontal", .vertical, .scroll),
    ("swipe-4", .vertical, nil),
  ])
  func theOverviewSharesNoGesture(name: String, axis: WorkspaceAxis, action: GestureAction?) {
    let bindings = GestureBindings(overview: [Self.binding(name)])
    #expect(bindings.clash(on: axis)?.action == action)
  }

  @Test func switchingAndScrollingMayShareAGesture() {
    let bindings = GestureBindings(scroll: [Self.binding("swipe-3-vertical")])
    #expect(bindings.clash(on: .vertical) == nil)
  }

  @Test func theClashNamesTheGestureAsResolved() {
    let bindings = GestureBindings(overview: [Self.binding("swipe-4"), Self.binding("swipe-3")])
    #expect(
      bindings.clash(on: .vertical)
        == GestureBindings.Clash(gesture: Self.gesture(3, .vertical), action: .workspaces))
  }
}
