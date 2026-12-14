import CoreGraphics

/// The widths tiled windows were seen to allow, on the workspace each is tiled on, laid out on
/// `area`: the visible frame of the workspace's display.
extension DisplayRows {
  /// Learns from a placement the widths the window allows. Returns whether its workspace's frames
  /// changed.
  package mutating func learnWidth(
    of windowID: WindowID, asked: CGRect, landed: CGRect, area: (DisplayKey) -> CGRect?,
    gaps: LayoutGaps
  ) -> Bool {
    guard let place = location(of: windowID), let area = area(entries[place.position].key)
    else { return false }
    return self[place.position][place.index].learnWidth(
      of: windowID, asked: asked, landed: landed, in: area, gaps: gaps)
  }

  /// Whether the window, reported at `frame`, is outside the widths it was seen to allow.
  package func widthLimits(
    of windowID: WindowID, areContradictedBy frame: CGRect, area: (DisplayKey) -> CGRect?,
    gaps: LayoutGaps
  ) -> Bool {
    guard let place = location(of: windowID), let area = area(entries[place.position].key)
    else { return false }
    return self[place.position][place.index].layoutStates.widthLimits(
      of: windowID, areContradictedBy: frame, in: area, gaps: gaps)
  }

  /// Drops the window's limits and learns no more for it. Returns whether its workspace's frames
  /// changed.
  package mutating func distrustWidthLimits(
    of windowID: WindowID, area: (DisplayKey) -> CGRect?, gaps: LayoutGaps
  ) -> Bool {
    guard let place = location(of: windowID), let area = area(entries[place.position].key)
    else { return false }
    return self[place.position][place.index].distrustWidthLimits(
      of: windowID, in: area, gaps: gaps)
  }
}
