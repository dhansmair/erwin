import CoreGraphics

/// A window as tiling knows it: its ID, and the narrowest and widest it was seen to be, in
/// thousandths of the view. An app may keep its window within widths it tells no one
/// (`macos-behaviour.md`), so they are learned from the width it takes when asked for another.
package struct TiledWindow: Equatable, Sendable {
  /// A terminal rounds its width to whole characters: a few points off is no limit, and taking it
  /// for one would narrow its column a little more at every placement.
  static let widthTolerance: CGFloat = 20

  package let id: WindowID
  package private(set) var minWidth: Int?
  package private(set) var maxWidth: Int?

  package init(_ id: WindowID, minWidth: Int? = nil, maxWidth: Int? = nil) {
    self.id = id
    self.minWidth = minWidth
    self.maxWidth = maxWidth
  }

  /// `width` kept within what every one of `windows` allows, sharing a column: no wider than the
  /// narrowest maximum, and no narrower than the widest minimum, which wins as a window can't be
  /// made narrower than it allows.
  static func width(_ width: Int, allowedBy windows: some Sequence<TiledWindow>) -> Int {
    var bounded = width
    if let maxWidth = windows.compactMap(\.maxWidth).min() { bounded = min(bounded, maxWidth) }
    if let minWidth = windows.compactMap(\.minWidth).max() { bounded = max(bounded, minWidth) }
    return bounded
  }

  /// The narrowest it was seen to be, in points on `area`.
  func narrowest(in area: CGRect, gaps: LayoutGaps) -> CGFloat? {
    minWidth.map { CGFloat(StripGeometry(area: area, gaps: gaps).width(of: $0, at: 0)) }
  }

  /// The window once, asked to be `asked` on `area`, it landed at `landed` in a strip there.
  func learningWidth(
    asked: CGRect, landed: CGRect, in area: CGRect, gaps: LayoutGaps
  ) -> TiledWindow {
    let taken = StripGeometry(area: area, gaps: gaps).columnWidth(spanning: landed.width)
    var learned = self
    if landed.width < asked.width - Self.widthTolerance {
      learned.maxWidth = taken
      if let minWidth, minWidth > taken { learned.minWidth = taken }
    } else if landed.width > asked.width + Self.widthTolerance {
      learned.minWidth = taken
      if let maxWidth, maxWidth < taken { learned.maxWidth = taken }
    }
    return learned
  }

  /// Whether the window reported at `frame` on `area` is more than the tolerance outside the
  /// widths it was seen to allow: one of them came from a size its app reported before it had
  /// taken the one asked for.
  func isWidthContradicted(by frame: CGRect, in area: CGRect, gaps: LayoutGaps) -> Bool {
    guard minWidth != nil || maxWidth != nil, area.contains(frame) else { return false }
    let geometry = StripGeometry(area: area, gaps: gaps)
    let points = { (width: Int) in CGFloat(geometry.width(of: width, at: 0)) }
    if let maxWidth, frame.width > points(maxWidth) + Self.widthTolerance { return true }
    if let minWidth, frame.width < points(minWidth) - Self.widthTolerance { return true }
    return false
  }
}
