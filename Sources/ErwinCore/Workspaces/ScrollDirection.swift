import CoreGraphics

/// Which way the view scrolls when changing workspaces. The workspaces sit in a row, side by
/// side (a horizontal slide, because macOS won't let windows leave through the top or bottom of
/// the display; see `Parking`). Moving to the `next` workspace slides the current windows out to
/// the left while the next workspace's windows come in from the right.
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
