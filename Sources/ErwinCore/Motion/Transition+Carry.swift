import CoreGraphics

extension Transition {
  /// A window carried onto another display: `window`, from where it is, into `slot`, landing last
  /// and easing out, while the others go from their slots in `before` to those in `after` first,
  /// the display it goes to making room and the one it left closing the gap (`CarryTiming`).
  package init(
    carrying window: Placement, into slot: CGRect, retiling before: [Placement],
    to after: [Placement], duration: Duration
  ) {
    let others = Transition(
      retiling: before.filter { $0.id != window.id }, to: after.filter { $0.id != window.id },
      duration: duration)
    let sizes =
      window.frame.size == slot.size
      ? nil : Track.Sizes(start: window.frame.size, end: slot.size)
    let carried = Track(
      id: window.id, start: window.frame.origin, end: slot.origin, sizes: sizes,
      span: CarryTiming.window, pace: .easeOut)
    self.init(
      tracks: others.tracks.map { $0.during(CarryTiming.others) } + [carried],
      finals: others.finals + [Placement(id: window.id, frame: slot)], duration: duration)
  }
}
