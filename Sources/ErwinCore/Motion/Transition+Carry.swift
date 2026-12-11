import CoreGraphics

extension Transition {
  /// A window carried onto another display: `window`, from where it is on `source`, into `slot`
  /// on `target`, landing last, while the others go from where they are in `before` to their
  /// slots in `after` first, the display it goes to making room and the one it left closing the
  /// gap (`CarryTiming`). The window crosses the border in one jump (`Track.across`).
  package init(
    carrying window: Placement, from source: DisplayInfo, into slot: CGRect,
    on target: DisplayInfo, retiling before: [Placement], to after: [Placement],
    duration: Duration
  ) {
    let others = Transition(
      retiling: before.filter { $0.id != window.id }, to: after.filter { $0.id != window.id },
      duration: duration)
    let carried = Track.across(window, from: source, into: slot, on: target)
    self.init(
      tracks: others.tracks.map { $0.during(CarryTiming.others) } + [carried],
      finals: others.finals + [Placement(id: window.id, frame: slot)], duration: duration)
  }

  /// The windows of the display a carried window left, from where they are (`before`) to their
  /// slots (`after`), closing the gap before the window lands (`CarryTiming.others`). Those
  /// already in their slots take no part.
  package mutating func closeGap(from before: [Placement], to after: [Placement]) {
    let closing = Transition(retiling: before, to: after, duration: .zero)
    tracks += closing.tracks.map { $0.during(CarryTiming.others) }
    finals += closing.finals
  }
}
