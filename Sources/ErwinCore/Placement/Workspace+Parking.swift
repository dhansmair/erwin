import CoreGraphics

extension Workspace {
  /// Where every window rests on `display`: the windows in view in their slots, the others
  /// parked at the display's edge, keeping the size they'll have in view.
  package func restingPlacements(on display: DisplayInfo, gaps: LayoutGaps) -> [Placement] {
    let area = display.visibleFrame
    return arrangement(in: area, gaps: gaps).map { placement in
      display.shows(placement.frame)
        ? placement
        : Placement(id: placement.id, frame: Parking.frame(for: placement.frame, on: display))
    }
  }

  /// Where the floating windows that can be seen go when the workspace comes onto `display`:
  /// where each was when it left the screen, or, for one it doesn't know that of, the frame
  /// `current` gives. A frame parked at the display's edge is pulled onto it, and one on another
  /// of `displays` (the workspace moved display) is carried over to the same place.
  package func floatingPlacements(
    on display: DisplayInfo, among displays: [DisplayInfo], current: (WindowID) -> CGRect?
  ) -> [Placement] {
    shownFloating.compactMap { windowID in
      placementComingBack(windowID, onto: display, among: displays, current: current)
    }
  }

  /// Where the floating windows that can be seen are when the workspace is in view: where each is
  /// now on the workspace in view, and where it comes back to on a parked one. On the workspace in
  /// view, a window still parked is about to slide in: it is where it comes back to.
  package func shownFloatingPlacements(
    isInView: Bool, on display: DisplayInfo, among displays: [DisplayInfo],
    current: (WindowID) -> CGRect?
  ) -> [Placement] {
    guard isInView else {
      return floatingPlacements(on: display, among: displays, current: current)
    }
    return shownFloating.compactMap { windowID in
      if let now = current(windowID), !Parking.isParked(now, on: display) {
        return Placement(id: windowID, frame: now)
      }
      return placementComingBack(windowID, onto: display, among: displays, current: current)
    }
  }

  private func placementComingBack(
    _ windowID: WindowID, onto display: DisplayInfo, among displays: [DisplayInfo],
    current: (WindowID) -> CGRect?
  ) -> Placement? {
    (floatingFrame(of: windowID) ?? current(windowID)).map { frame in
      Placement(id: windowID, frame: Self.frameBrought(frame, onto: display, from: displays))
    }
  }

  private static func frameBrought(
    _ frame: CGRect, onto display: DisplayInfo, from displays: [DisplayInfo]
  ) -> CGRect {
    if Parking.isParked(frame, on: display) { return Parking.pulledIn(frame, on: display) }
    guard let source = DisplayGeometry.display(containing: frame, in: displays),
      source.key != display.key
    else { return frame }
    let shown = Parking.isParked(frame, on: source) ? Parking.pulledIn(frame, on: source) : frame
    return DisplayGeometry.frame(shown, carriedFrom: source, to: display)
  }
}
