import CoreGraphics

extension Transition {
  /// A window carried onto another display: `window`, from where it is on `source`, into `slot`
  /// on `target`, landing last, while the others go from where they are in `before` to their
  /// slots in `after` first, the display it goes to making room and the one it left closing the
  /// gap (`CarryTiming`). The window crosses the border in one jump (`BorderCrossing`), where its
  /// way divides, though never so near either end that a leg vanishes.
  package init(
    carrying window: Placement, from source: DisplayInfo, into slot: CGRect,
    on target: DisplayInfo, retiling before: [Placement], to after: [Placement],
    duration: Duration
  ) {
    let others = Transition(
      retiling: before.filter { $0.id != window.id }, to: after.filter { $0.id != window.id },
      duration: duration)
    let crossing = BorderCrossing(from: window.frame, on: source, to: slot, on: target)
    let carried = Track(
      id: window.id, start: window.frame.origin, end: slot.origin,
      sizes: Track.Sizes(start: window.frame.size, end: slot.size), span: CarryTiming.window,
      jump: Track.Jump(
        exit: crossing.exit, entry: crossing.entry,
        share: crossing.share.clamped(to: CarryTiming.jump)))
    self.init(
      tracks: others.tracks.map { $0.during(CarryTiming.others) } + [carried],
      finals: others.finals + [Placement(id: window.id, frame: slot)], duration: duration)
  }
}
