import CoreGraphics

extension Transition {
  /// Windows going from their slots in `before` to their slots in `after`, each in a straight
  /// line, changing its size along the way; those whose slot stays the same take no part. For
  /// windows of more than one display, none of them out of view (a carry); a workspace's windows
  /// on one display retile with `init(retiling:to:on:duration:)`, which parks those out of view.
  package init(retiling before: [Placement], to after: [Placement], duration: Duration) {
    let old = Dictionary(before.map { ($0.id, $0.frame) }, uniquingKeysWith: { first, _ in first })
    var tracks: [Track] = []
    var finals: [Placement] = []
    for placement in after {
      guard let previous = old[placement.id], previous != placement.frame else { continue }
      let sizes =
        previous.size == placement.frame.size
        ? nil : Track.Sizes(start: previous.size, end: placement.frame.size)
      tracks.append(
        Track(id: placement.id, start: previous.origin, end: placement.frame.origin, sizes: sizes))
      finals.append(placement)
    }
    self.init(tracks: tracks, finals: finals, duration: duration)
  }

  /// A workspace's windows going from their frames in `before` to those in `after`, both its
  /// `arrangement` on `display`, in every layout: those in view slide and change size, those
  /// coming into or leaving the view (in a layout that scrolls) wait at the display's edge and
  /// park, those out of view at both ends stay parked (see `ScrollPlan`). It takes `duration`, or
  /// a slide's for `nil`.
  package init(
    retiling before: [Placement], to after: [Placement], on display: DisplayInfo,
    duration: Duration?
  ) {
    self = ScrollPlan(from: before, to: after, on: display).transition
    self.duration = duration
  }
}
