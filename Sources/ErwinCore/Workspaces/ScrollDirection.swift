import CoreGraphics

/// Which neighbour a switch of workspaces goes to. With the workspaces side by side, moving to
/// the `next` one slides the current windows out to the left while the next workspace's windows
/// come in from the right: horizontally, because macOS won't let windows leave through the top
/// or bottom of the display (see `Parking`). With them one above the other, `next` is the one
/// below, and the windows jump (`SlideMotion`).
package enum ScrollDirection: Equatable, Sendable {
  case prev
  case next

  /// How far outgoing windows travel along the workspaces, for a visible frame that long (its
  /// width on a row); incoming windows start the same distance away on the opposite side.
  package func outgoingOffset(distance: CGFloat) -> CGFloat {
    self == .next ? -distance : distance
  }

  package var opposite: ScrollDirection {
    self == .next ? .prev : .next
  }

  /// The neighbour that content moved by `offset` display widths brings into view: moving left
  /// (negative) shows the next one, moving right the previous one, and nothing at 0.
  package init?(revealedBy offset: Double) {
    guard offset != 0 else { return nil }
    self = offset < 0 ? .next : .prev
  }
}
