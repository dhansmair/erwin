/// What a swipe did. Sideways it begins, moves and ends; offsets and velocities are in trackpad
/// widths: an offset of 0.25 means the fingers moved a quarter of the trackpad to the right since
/// the swipe began (negative is to the left). Up or down it is one step, once the fingers have
/// travelled far enough. Knows nothing about what the swipe does; that is up to whoever listens.
package enum SwipeUpdate: Equatable, Sendable {
  /// Up or down, once per contact.
  case vertical(VerticalSwipe)
  case began
  case moved(offset: Double)
  /// The fingers lifted (or more joined). `velocity` is in trackpad widths per second over the
  /// last moments of the swipe.
  case ended(velocity: Double)
}
