/// When, within an animation that carries a window, the window moves and when the others do: the
/// others start at once and the window waits a little, as if lifted, then lands last, in the room
/// made for it: where it goes, then why, then the window going there. With the window first, it
/// reached its slot while the old workspace was still in view; with both moving together, it
/// seemed to stay where it was.
package enum CarryTiming {
  /// The carried window, easing out (`Track.Pace.easeOut`).
  package static let window = 0.2...1.0
  /// The windows around it: the workspaces sliding underneath, or those making room and closing
  /// the gap.
  package static let others = 0.0...0.85
  /// Where within its own time a window carried onto another display may jump across the border:
  /// by the length of its way on either side, but never so near either end that a leg vanishes
  /// (a slot just past the border left nothing to ease into).
  package static let jump = 0.25...0.75
}
