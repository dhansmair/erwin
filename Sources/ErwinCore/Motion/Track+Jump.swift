import CoreGraphics

extension Track {
  /// A jump in a window's way, for a window carried onto another display: it goes up to `exit`,
  /// jumps to `entry` once it is `share` of the way along (0 to 1, by the eased progress), and goes
  /// on from there to the track's end. Never in between, so it never straddles the border
  /// (`BorderCrossing`).
  package struct Jump: Equatable, Sendable {
    package let exit: CGRect
    package let entry: CGRect
    package let share: Double

    package init(exit: CGRect, entry: CGRect, share: Double) {
      self.exit = exit
      self.entry = entry
      self.share = share
    }
  }

  /// The way of `window`, from where it is on `source`, into `slot` on `target`: across the
  /// border in one jump (`BorderCrossing`), where its way divides, though never so near either
  /// end that a leg vanishes, over the carried window's span.
  package static func across(
    _ window: Placement, from source: DisplayInfo, into slot: CGRect, on target: DisplayInfo
  ) -> Track {
    let crossing = BorderCrossing(from: window.frame, on: source, to: slot, on: target)
    return Track(
      id: window.id, start: window.frame.origin, end: slot.origin,
      sizes: Sizes(start: window.frame.size, end: slot.size), span: CarryTiming.window,
      jump: Jump(
        exit: crossing.exit, entry: crossing.entry,
        share: crossing.share.clamped(to: CarryTiming.jump)))
  }
}
