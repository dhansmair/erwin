import ErwinCore

/// The gestures of the default bindings: three fingers.
extension SwipeGesture {
  package static let sideways = SwipeGesture(fingers: 3, direction: .horizontal)
  package static let upAndDown = SwipeGesture(fingers: 3, direction: .vertical)
}
