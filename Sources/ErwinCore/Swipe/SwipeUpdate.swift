/// What a swipe did: it begins, moves and ends. Whichever way the fingers go, travel and
/// velocity count the same way: fingers going left or up bring in the next (negative), right or
/// down the previous (positive), as fingers going right bring in the workspace on the left. They
/// are in trackpad widths for a horizontal swipe and trackpad heights for a vertical one: a travel
/// of 0.25 means the fingers moved a quarter of the trackpad right, or down, since the swipe
/// began. Knows nothing about what the swipe does; that is up to whoever listens.
package enum SwipeUpdate: Equatable, Sendable {
  /// `towards`: the way the fingers first went.
  case began(SwipeGesture, towards: ScrollDirection)
  case moved(travel: Double)
  /// The fingers lifted, their number changed, or a vertical swipe turned sideways (with no
  /// velocity). `velocity` is in travel per second over the last moments of the swipe.
  case ended(velocity: Double)
}
