/// One gesture a setting under `[gestures]` names: `swipe-3`, or with its direction,
/// `swipe-3-vertical`. Without a direction, the action it is bound to gives it one
/// (`GestureAction.direction(on:)`).
package struct GestureBinding: Hashable, Sendable {
  package static let fingerCounts = 3...4

  package let fingers: Int
  package let direction: SwipeGesture.Direction?

  /// Three fingers, the direction of the action they are bound to.
  package static let swipe3 = Self(checked: 3, direction: nil)

  package init?(fingers: Int, direction: SwipeGesture.Direction? = nil) {
    guard Self.fingerCounts.contains(fingers) else { return nil }
    self.init(checked: fingers, direction: direction)
  }

  private init(checked fingers: Int, direction: SwipeGesture.Direction?) {
    self.fingers = fingers
    self.direction = direction
  }

  /// Every binding there is, in the order the docs list them.
  package static let all: [Self] = fingerCounts.flatMap { fingers in
    ([nil] + SwipeGesture.Direction.allCases).map { Self(checked: fingers, direction: $0) }
  }

  package func gesture(for action: GestureAction, on axis: WorkspaceAxis) -> SwipeGesture {
    SwipeGesture(fingers: fingers, direction: direction ?? action.direction(on: axis))
  }
}

extension GestureBinding: RawRepresentable {
  package init?(rawValue: String) {
    guard let binding = Self.all.first(where: { $0.rawValue == rawValue }) else { return nil }
    self = binding
  }

  package var rawValue: String {
    ["swipe-\(fingers)", direction?.rawValue].compactMap { $0 }.joined(separator: "-")
  }
}
