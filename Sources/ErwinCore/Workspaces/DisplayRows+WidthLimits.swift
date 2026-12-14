import CoreGraphics

extension DisplayRows {
  /// Learns from a placement of a tiled window the widths it allows, on its workspace laid out on
  /// `area`, the visible frame of the workspace's display. Returns whether they changed.
  package mutating func learnWidth(
    of windowID: WindowID, asked: CGRect, landed: CGRect, area: (DisplayKey) -> CGRect?,
    gaps: LayoutGaps
  ) -> Bool {
    guard let place = location(of: windowID), let area = area(entries[place.position].key)
    else { return false }
    return self[place.position][place.index].learnWidth(
      of: windowID, asked: asked, landed: landed, in: area, gaps: gaps)
  }
}
