import CoreGraphics
import ErwinCore

/// A slide in progress. `finals` is where every window involved must end up, whether the slide
/// runs to the end or is cut short.
struct Slide {
  let id: Int
  let task: Task<Void, Never>
  let finals: [Placement]
  /// Where the slide last put each window it moves, for a carry that takes over before it is
  /// done.
  var frames: [WindowID: CGRect]
}
