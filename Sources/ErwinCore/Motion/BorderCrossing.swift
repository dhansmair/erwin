import CoreGraphics

/// How a carried window gets from one display to another: on the display it leaves, to its edge
/// facing the other display (`exit`), then in one step to the matching edge of the other display
/// (`entry`), then on into its slot. macOS snaps a window that straddles the border to the
/// display holding more of it, below that display's menu bar, so a window moved across step by
/// step jumps back and forth (`macos-behaviour.md`); one jump, where macOS forces one anyway,
/// reads better. Its size goes towards the slot's on the way, as far as the display it leaves
/// has room for.
package struct BorderCrossing: Equatable, Sendable {
  package let exit: CGRect
  package let entry: CGRect
  /// How much of the way lies before the jump, from 0 to 1: where in its time the window jumps.
  package let share: Double

  /// `frame` is where the window is on `source`; `slot` is where it goes on `target`.
  package init(from frame: CGRect, on source: DisplayInfo, to slot: CGRect, on target: DisplayInfo)
  {
    let leaving = source.visibleFrame
    let arriving = target.visibleFrame
    // The slot fits the display it is on; the display left may be smaller.
    let size = CGSize(
      width: min(slot.width, leaving.width), height: min(slot.height, leaving.height))
    let side = Side(of: target.frame, from: source.frame)
    exit = Self.edge(side, of: leaving, size: size, near: slot.origin)
    entry = Self.edge(side.opposite, of: arriving, size: size, near: slot.origin)
    let before = Self.distance(frame, exit)
    let after = Self.distance(entry, slot)
    share = before + after > 0 ? before / (before + after) : 0.5
  }

  /// A frame of `size` inside `area`, against its `side`, as near `point` as fits along it.
  private static func edge(_ side: Side, of area: CGRect, size: CGSize, near point: CGPoint)
    -> CGRect
  {
    let across = point.x.clamped(to: area.minX...max(area.minX, area.maxX - size.width))
    let down = point.y.clamped(to: area.minY...max(area.minY, area.maxY - size.height))
    let origin: CGPoint =
      switch side {
      case .above: CGPoint(x: across, y: area.minY)
      case .below: CGPoint(x: across, y: area.maxY - size.height)
      case .left: CGPoint(x: area.minX, y: down)
      case .right: CGPoint(x: area.maxX - size.width, y: down)
      }
    return CGRect(origin: origin, size: size)
  }

  private static func distance(_ start: CGRect, _ end: CGRect) -> Double {
    Double(hypot(end.minX - start.minX, end.minY - start.minY))
  }

  /// Where a display lies from another, in Accessibility coordinates (y grows downwards).
  private enum Side {
    case above, below, left, right

    /// The side the display at `target` lies on from the one at `source`: the one it lies
    /// furthest out past, so a display set off diagonally counts by its larger offset. On a tie
    /// (displays meeting at a corner) a side beside it wins.
    init(of target: CGRect, from source: CGRect) {
      let past: [(Side, CGFloat)] = [
        (.left, source.minX - target.maxX), (.right, target.minX - source.maxX),
        (.above, source.minY - target.maxY), (.below, target.minY - source.maxY),
      ]
      // `max(by:)` keeps the first of equal ones.
      self = past.max { $0.1 < $1.1 }?.0 ?? .right
    }

    var opposite: Side {
      switch self {
      case .above: .below
      case .below: .above
      case .left: .right
      case .right: .left
      }
    }
  }
}
