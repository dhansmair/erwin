import CoreGraphics

/// The narrowest and widest a window was seen to be, in thousandths of the view: an app may keep
/// its window within limits it tells no one (`macos-behaviour.md`), so they are learned from the
/// width it takes when asked for another.
package struct WidthLimits: Equatable, Sendable {
  /// A terminal rounds its width to whole characters: a few points off is no limit, and taking it
  /// for one would narrow its column a little more at every placement.
  static let tolerance: CGFloat = 20

  package private(set) var minimum: Int?
  package private(set) var maximum: Int?

  package init(minimum: Int? = nil, maximum: Int? = nil) {
    self.minimum = minimum
    self.maximum = maximum
  }

  /// The limits of windows sharing a column: the widest minimum and the narrowest maximum.
  static func combined(_ limits: some Sequence<WidthLimits>) -> WidthLimits {
    limits.reduce(into: WidthLimits()) { combined, limits in
      combined.minimum = [combined.minimum, limits.minimum].compactMap { $0 }.max()
      combined.maximum = [combined.maximum, limits.maximum].compactMap { $0 }.min()
    }
  }

  /// `width` kept within the limits. A window can't be made narrower than it allows, so the
  /// minimum wins over a maximum below it.
  func bounding(_ width: Int) -> Int {
    let capped = maximum.map { min(width, $0) } ?? width
    return minimum.map { max(capped, $0) } ?? capped
  }

  /// The limits once a window asked to be `asked` landed at `landed` in a strip on `area`. Only a
  /// frame asked for wholly on the area tells: at a display's edge macOS cuts the size itself.
  func learning(
    asked: CGRect, landed: CGRect, in area: CGRect, gaps: LayoutGaps
  ) -> WidthLimits {
    guard area.contains(asked) else { return self }
    let taken = StripGeometry(area: area, gaps: gaps).columnWidth(spanning: landed.width)
    var learned = self
    if landed.width < asked.width - Self.tolerance {
      learned.maximum = taken
      if let minimum, minimum > taken { learned.minimum = taken }
    } else if landed.width > asked.width + Self.tolerance {
      learned.minimum = taken
      if let maximum, maximum < taken { learned.maximum = taken }
    }
    return learned
  }

  /// Whether a window reported at `frame` on `area` is more than the tolerance outside the limits:
  /// one of them was learned from a size the app reported before it had taken the one asked for.
  func isContradicted(by frame: CGRect, in area: CGRect, gaps: LayoutGaps) -> Bool {
    guard minimum != nil || maximum != nil, area.contains(frame) else { return false }
    let geometry = StripGeometry(area: area, gaps: gaps)
    let points = { (width: Int) in CGFloat(geometry.width(of: width, at: 0)) }
    if let maximum, frame.width > points(maximum) + Self.tolerance { return true }
    if let minimum, frame.width < points(minimum) - Self.tolerance { return true }
    return false
  }
}
