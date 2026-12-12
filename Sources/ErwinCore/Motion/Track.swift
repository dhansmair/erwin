import CoreGraphics

/// One window's path during an animation: a straight line from `start` to `end` (top-left
/// corners in Accessibility coordinates), with x kept inside `allowedX`. `start` and `end` may
/// lie outside it; `position(at:)` is where the window really goes.
package struct Track: Equatable, Sendable {
  package let id: WindowID
  package let start: CGPoint
  package let end: CGPoint
  /// The horizontal positions the window may take. Every window of a slide moves by the same
  /// distance, and one that reaches the edge of this range waits there instead of being asked
  /// for a position macOS would pull back on screen.
  package let allowedX: ClosedRange<CGFloat>
  /// The sizes the window goes between, for a window that changes size along the way; `nil` for
  /// one that keeps its size.
  package let sizes: Sizes?
  /// The part of the animation's progress in which this window moves: before it the window
  /// waits at `start`, after it at `end`, so windows of one animation can move at different
  /// times and speeds.
  package let span: ClosedRange<Double>
  package let pace: Pace
  /// For a window carried onto another display, where it jumps across the border.
  package let jump: Jump?

  package init(
    id: WindowID,
    start: CGPoint,
    end: CGPoint,
    allowedX: ClosedRange<CGFloat> = -CGFloat.infinity...CGFloat.infinity,
    sizes: Sizes? = nil,
    span: ClosedRange<Double> = 0...1,
    pace: Pace = .easeInOut,
    jump: Jump? = nil
  ) {
    self.id = id
    self.start = start
    self.end = end
    self.allowedX = allowedX
    self.sizes = sizes
    self.span = span
    self.pace = pace
    self.jump = jump
  }

  package func during(_ span: ClosedRange<Double>) -> Track {
    Track(
      id: id, start: start, end: end, allowedX: allowedX, sizes: sizes, span: span, pace: pace,
      jump: jump)
  }

  /// A window that keeps its size along a track says nothing of what that size is, so the size at
  /// the end comes with the new start.
  package func starting(from frame: CGRect, endingAt endSize: CGSize) -> Track {
    Track(
      id: id, start: frame.origin, end: end, allowedX: allowedX,
      sizes: endSize == frame.size ? nil : Sizes(start: frame.size, end: endSize),
      span: span, pace: pace, jump: jump)
  }

  /// A window leaving the display from `frame`, in the direction the view scrolls.
  package static func leaving(
    _ id: WindowID, from frame: CGRect, direction: ScrollDirection, on display: DisplayInfo
  ) -> Track {
    let offset = direction.outgoingOffset(distance: display.visibleFrame.width)
    return Track(
      id: id, start: frame.origin, end: frame.offsetBy(dx: offset, dy: 0).origin,
      allowedX: Parking.allowedX(width: frame.width, on: display))
  }

  /// A window entering the display into `slot`, from the side opposite to where the current
  /// windows leave.
  package static func entering(
    _ id: WindowID, into slot: CGRect, direction: ScrollDirection, on display: DisplayInfo
  ) -> Track {
    let offset = direction.outgoingOffset(distance: display.visibleFrame.width)
    return Track(
      id: id, start: slot.offsetBy(dx: -offset, dy: 0).origin, end: slot.origin,
      allowedX: Parking.allowedX(width: slot.width, on: display))
  }

  /// The position at `progress` (0 is `start`, 1 is `end`; values outside are clamped), eased
  /// by `pace` within `span`, rounded to whole points so apps aren't asked for fractional
  /// positions, and with x kept inside `allowedX`. The easing runs over the whole path, so the
  /// windows of a slide move together like one page and each stops when it reaches the edge.
  package func position(at progress: Double) -> CGPoint {
    position(at: progress, easing: pace.eased)
  }

  /// The size at `progress`, eased like `position(at:)`.
  package func size(at progress: Double) -> CGSize? {
    size(at: progress, easing: pace.eased)
  }

  /// The position at `progress` with another easing; `Easing.linear` keeps the window exactly
  /// in step with whatever drives the progress, such as fingers on the trackpad.
  package func position(at progress: Double, easing: (Double) -> Double) -> CGPoint {
    let leg = leg(at: easing(local(progress)))
    let along = (leg.start.minX + (leg.end.minX - leg.start.minX) * leg.along).rounded()
    return CGPoint(
      x: CGFloat(along).clamped(to: allowedX),
      y: (leg.start.minY + (leg.end.minY - leg.start.minY) * leg.along).rounded())
  }

  /// The size at `progress`, eased like the position and rounded to whole points; `nil` for a
  /// window that keeps its size.
  package func size(at progress: Double, easing: (Double) -> Double) -> CGSize? {
    guard sizes != nil else { return nil }
    let leg = leg(at: easing(local(progress)))
    return CGSize(
      width: (leg.start.width + (leg.end.width - leg.start.width) * leg.along).rounded(),
      height: (leg.start.height + (leg.end.height - leg.start.height) * leg.along).rounded())
  }

  /// Which part of the way the window is on, `eased` along all of it: the whole way, or with a
  /// jump, up to the exit or on from the entry.
  private func leg(at eased: Double) -> Leg {
    let first = CGRect(origin: start, size: sizes?.start ?? .zero)
    let last = CGRect(origin: end, size: sizes?.end ?? .zero)
    guard let jump else { return Leg(start: first, end: last, along: eased) }
    if eased < jump.share { return Leg(start: first, end: jump.exit, along: eased / jump.share) }
    let rest = jump.share < 1 ? (eased - jump.share) / (1 - jump.share) : 1
    return Leg(start: jump.entry, end: last, along: rest)
  }

  /// A part of a window's way, and how far along it the window is.
  private struct Leg {
    let start: CGRect
    let end: CGRect
    let along: Double
  }

  /// The animation's `progress` as progress along `span`.
  private func local(_ progress: Double) -> Double {
    let length = span.upperBound - span.lowerBound
    guard length > 0 else { return progress < span.lowerBound ? 0 : 1 }
    return ((progress - span.lowerBound) / length).clamped(to: 0...1)
  }
}
