import CoreGraphics

/// Where windows of inactive workspaces wait: just past the display's parking edge (the right
/// edge of its visible frame, or the left one when another display lies to the right), at their
/// own height, with one point still overlapping it.
///
/// macOS (measured on 26.7) only accepts a window position that overlaps the visible frame (the
/// display minus the menu bar and Dock) by at least a point horizontally; anything further is
/// pulled 40 points back in. Vertically it is stricter: a window can't go above the menu bar, and
/// 32 points of it must stay visible at the bottom. So the side edges are the only places a window
/// can almost disappear, and workspaces slide horizontally.
package enum Parking {
  /// How much of a parked window stays inside the visible frame, in points.
  static let visibleSliver: CGFloat = 1

  /// The parked frame for a window that is at `frame` on `display`. The size and height are
  /// kept, so the window doesn't have to be resized when it comes back and can slide straight
  /// in from where it waits.
  package static func frame(for frame: CGRect, on display: DisplayInfo) -> CGRect {
    let left =
      switch display.parkingEdge {
      case .right: display.visibleFrame.maxX - visibleSliver
      case .left: display.visibleFrame.minX - frame.width + visibleSliver
      }
    return CGRect(origin: CGPoint(x: left, y: frame.minY), size: frame.size)
  }

  /// Where a window whose slot is `placement` rests on `display`: in its slot if the display
  /// shows it, else parked.
  package static func resting(_ placement: Placement, on display: DisplayInfo) -> Placement {
    display.shows(placement.frame)
      ? placement : Placement(id: placement.id, frame: frame(for: placement.frame, on: display))
  }

  /// Whether a window at `frame` waits at either side edge of `display`, showing no more than
  /// the sliver: an erwind that crashed or was killed leaves windows there.
  package static func isParked(_ frame: CGRect, on display: DisplayInfo) -> Bool {
    let visible = display.visibleFrame
    let overlap = min(frame.maxX, visible.maxX) - max(frame.minX, visible.minX)
    // macOS rounds window positions to whole points, so allow for a point more.
    return overlap > 0 && overlap <= visibleSliver + 1
  }

  /// `frame` moved sideways just far enough to lie within the visible frame of `display` (to its
  /// left edge if it is wider), so a parked window can be seen again.
  package static func pulledIn(_ frame: CGRect, on display: DisplayInfo) -> CGRect {
    let visible = display.visibleFrame
    let left = max(visible.minX, min(frame.minX, visible.maxX - frame.width))
    return CGRect(origin: CGPoint(x: left, y: frame.minY), size: frame.size)
  }

  /// The horizontal positions a window of `width` may take on `display`: from hanging off the
  /// left edge of the visible frame to hanging off its right edge, a point showing either way,
  /// as far as macOS accepts; at an edge with a neighbouring display, no further past than
  /// `NeighbourEdge` allows.
  package static func allowedX(width: CGFloat, on display: DisplayInfo) -> ClosedRange<CGFloat> {
    let visible = display.visibleFrame
    let reach = NeighbourEdge.reach(width: width)
    let lowest =
      display.neighbours.contains(.left)
      ? visible.minX - reach : visible.minX - width + visibleSliver
    let highest =
      display.neighbours.contains(.right)
      ? visible.maxX - width + reach : visible.maxX - visibleSliver
    return lowest...max(lowest, highest)
  }
}
