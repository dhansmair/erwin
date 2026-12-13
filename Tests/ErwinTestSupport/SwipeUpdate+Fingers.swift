import ErwinCore

/// Swipes as the fingers move, three of them unless said: sideways `offset` grows to the right, vertical
/// `travel` grows upwards, as the trackpad counts them.
extension SwipeUpdate {
  package enum VerticalSwipe {
    case upward
    case downward
  }

  /// Three fingers start sideways; which way doesn't matter to anything but the overview.
  package static let began = began(.sideways, towards: .next)

  package static func moved(offset: Double) -> Self {
    .moved(travel: offset)
  }

  package static func verticalBegan(_ direction: VerticalSwipe, fingers: Int = 3) -> Self {
    .began(
      SwipeGesture(fingers: fingers, direction: .vertical),
      towards: direction == .upward ? .next : .prev)
  }

  package static func verticalMoved(travel: Double) -> Self {
    .moved(travel: -travel)
  }

  package static func verticalEnded(velocity: Double) -> Self {
    .ended(velocity: -velocity)
  }
}
