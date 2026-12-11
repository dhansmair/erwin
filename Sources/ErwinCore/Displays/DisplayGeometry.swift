import CoreGraphics

package enum DisplayGeometry {
  /// The flip between the two coordinate systems is its own inverse.
  package static func appKitRect(fromAX rect: CGRect, primaryScreenHeight: CGFloat) -> CGRect {
    axRect(fromAppKit: rect, primaryScreenHeight: primaryScreenHeight)
  }

  /// Converts an AppKit rectangle (origin bottom-left of the primary display, y grows upwards)
  /// to Accessibility coordinates (origin top-left, y grows downwards).
  package static func axRect(fromAppKit rect: CGRect, primaryScreenHeight: CGFloat) -> CGRect {
    CGRect(
      x: rect.minX,
      y: primaryScreenHeight - rect.maxY,
      width: rect.width,
      height: rect.height
    )
  }

  /// The display a window belongs to: the one it overlaps most, or, if it overlaps none (for
  /// example a parked window), the one whose centre is closest. Ties go to the earlier display.
  package static func display(
    containing frame: CGRect, in displays: [DisplayInfo]
  ) -> DisplayInfo? {
    var best: (display: DisplayInfo, overlap: CGFloat)?
    for display in displays {
      let intersection = display.frame.intersection(frame)
      let overlap = intersection.isNull ? 0 : intersection.width * intersection.height
      if overlap > (best?.overlap ?? 0) {
        best = (display, overlap)
      }
    }
    if let best { return best.display }
    return displays.min {
      distance(from: frame, to: $0.frame) < distance(from: frame, to: $1.frame)
    }
  }

  /// `frame` on `source` moved to `target`, keeping its share of the display and its place in
  /// the room around it there: against an edge it stays against that edge, centred it stays
  /// centred. Its size scales by how much larger or smaller the target's visible area is, the same
  /// on both sides, so it keeps its shape and comes back to its size on the way back; then it is
  /// shrunk to fit. Along a side it filled on `source`, it had no place in that room, and is
  /// centred.
  package static func frame(
    _ frame: CGRect, carriedFrom source: DisplayInfo, to target: DisplayInfo
  ) -> CGRect {
    let from = source.visibleFrame
    let area = target.visibleFrame
    let scale =
      from.isEmpty ? 1 : ((area.width * area.height) / (from.width * from.height)).squareRoot()
    let size = CGSize(
      width: min((frame.width * scale).rounded(), area.width),
      height: min((frame.height * scale).rounded(), area.height))
    let across = share(frame.minX - from.minX, of: from.width - frame.width)
    let down = share(frame.minY - from.minY, of: from.height - frame.height)
    return CGRect(
      x: (area.minX + across * (area.width - size.width)).rounded(),
      y: (area.minY + down * (area.height - size.height)).rounded(), width: size.width,
      height: size.height)
  }

  /// How far into `room` an `offset` lies, from 0 to 1; a half when there is no room.
  private static func share(_ offset: CGFloat, of room: CGFloat) -> CGFloat {
    room > 0 ? (offset / room).clamped(to: 0...1) : 0.5
  }

  private static func distance(from first: CGRect, to second: CGRect) -> CGFloat {
    let deltaX = first.midX - second.midX
    let deltaY = first.midY - second.midY
    return (deltaX * deltaX + deltaY * deltaY).squareRoot()
  }
}
