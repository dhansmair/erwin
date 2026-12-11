import CoreGraphics
import ErwinCore

/// A running transition as a controller sees it: where it is taking its windows, and where it last
/// put each.
struct TransitionSnapshot {
  let finals: [Placement]
  let frames: [WindowID: CGRect]
}
