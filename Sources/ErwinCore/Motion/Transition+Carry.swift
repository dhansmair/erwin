import CoreGraphics

extension Transition {
  /// A window carried onto another display: `window`, from where it is on `source`, into `slot`
  /// on `target`, landing last, while the others go from their slots in `before` to those in
  /// `after` first, the display it goes to making room and the one it left closing the gap
  /// (`CarryTiming`). The window crosses the border in one jump (`BorderCrossing`): up to it
  /// speeding up, from it into its slot easing out.
  package init(
    carrying window: Placement, from source: DisplayInfo, into slot: CGRect,
    on target: DisplayInfo, retiling before: [Placement], to after: [Placement],
    duration: Duration
  ) {
    let others = Transition(
      retiling: before.filter { $0.id != window.id }, to: after.filter { $0.id != window.id },
      duration: duration)
    let crossing = BorderCrossing(from: window.frame, on: source, to: slot, on: target)
    let span = CarryTiming.window
    let share = crossing.share.clamped(to: CarryTiming.jump)
    let jump = span.lowerBound + (span.upperBound - span.lowerBound) * share
    let legs = [
      Self.leg(
        window.id, from: window.frame, to: crossing.exit, span: span.lowerBound...jump,
        pace: .easeIn),
      Self.leg(
        window.id, from: crossing.entry, to: slot, span: jump...span.upperBound, pace: .easeOut),
    ]
    self.init(
      tracks: others.tracks.map { $0.during(CarryTiming.others) } + legs,
      finals: others.finals + [Placement(id: window.id, frame: slot)], duration: duration)
  }

  private static func leg(
    _ id: WindowID, from start: CGRect, to end: CGRect, span: ClosedRange<Double>,
    pace: Track.Pace
  ) -> Track {
    // Sizes even where they are the same: a track without them says nothing of the window's size,
    // and `startFrames` would take the slot's for it.
    Track(
      id: id, start: start.origin, end: end.origin,
      sizes: Track.Sizes(start: start.size, end: end.size), span: span, pace: pace)
  }
}
