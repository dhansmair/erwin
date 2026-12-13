/// A swipe as erwin tells swipes apart: by the number of fingers and the way they move.
package struct SwipeGesture: Hashable, Sendable {
  package enum Direction: String, CaseIterable, Hashable, Sendable {
    case horizontal
    case vertical
  }

  package let fingers: Int
  package let direction: Direction

  package init(fingers: Int, direction: Direction) {
    self.fingers = fingers
    self.direction = direction
  }
}
