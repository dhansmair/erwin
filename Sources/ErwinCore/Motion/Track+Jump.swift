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
}
