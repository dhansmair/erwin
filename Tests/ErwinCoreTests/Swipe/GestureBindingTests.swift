import Testing

@testable import ErwinCore

@Suite("GestureBinding")
struct GestureBindingTests {
  @Test(arguments: [
    "swipe-3", "swipe-3-horizontal", "swipe-3-vertical", "swipe-4", "swipe-4-horizontal",
    "swipe-4-vertical",
  ])
  func aNameReadsBackAsItself(name: String) {
    #expect(GestureBinding(rawValue: name)?.rawValue == name)
  }

  @Test(arguments: ["swipe-2", "swipe-5", "swipe", "swipe-3-up", "pinch", "off", ""])
  func anythingElseIsNoBinding(name: String) {
    #expect(GestureBinding(rawValue: name) == nil)
  }

  @Test func onlyThreeOrFourFingersBind() {
    #expect(GestureBinding(fingers: 2) == nil)
    #expect(GestureBinding(fingers: 4)?.fingers == 4)
  }

  @Test(arguments: [
    // The action, the axis: the direction a binding without one gets.
    (GestureAction.workspaces, WorkspaceAxis.horizontal, SwipeGesture.Direction.horizontal),
    (.workspaces, .vertical, .vertical),
    (.scroll, .horizontal, .horizontal),
    (.scroll, .vertical, .horizontal),
    (.overview, .horizontal, .vertical),
    (.overview, .vertical, .vertical),
  ])
  func withoutADirectionTheActionGivesIt(
    action: GestureAction, axis: WorkspaceAxis, direction: SwipeGesture.Direction
  ) {
    #expect(
      GestureBinding.swipe3.gesture(for: action, on: axis)
        == SwipeGesture(fingers: 3, direction: direction))
  }

  @Test(arguments: GestureAction.allCases)
  func aDirectionGivenStands(action: GestureAction) throws {
    let binding = try #require(GestureBinding(fingers: 4, direction: .vertical))
    #expect(
      binding.gesture(for: action, on: .horizontal)
        == SwipeGesture(fingers: 4, direction: .vertical))
  }
}
