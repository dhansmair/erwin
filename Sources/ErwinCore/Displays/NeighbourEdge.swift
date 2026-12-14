import CoreGraphics

/// How far a window may reach past an edge of its display that has another display beside it.
/// macOS pulls a window more than about a third of its width past such an edge back within
/// 30 to 90 ms, and hands one further out to the other display, cutting it to that display's
/// height; up to 30% past, windows of every width stayed put (`macos-behaviour.md`). A quarter
/// leaves a margin. The part past the edge isn't drawn on the other display, with "Displays have
/// separate Spaces" on, which erwin needs.
package enum NeighbourEdge {
  static let reachShare: CGFloat = 0.25

  /// How far past the edge a window `width` wide may reach, in whole points.
  package static func reach(width: CGFloat) -> CGFloat {
    (width * reachShare).rounded(.down)
  }
}
