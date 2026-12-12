import CoreGraphics

/// Turns positions in thousandths of the view into points. A page (the whole view) is the area's
/// width minus the outer gaps, plus an inner gap, so a view of two half columns or one full
/// column fills the area exactly as `tall` with two windows and `full` do.
struct StripGeometry {
  private let box: IntegerBox
  private let page: Int
  private let areaMinX: Int
  private let areaMaxX: Int
  private let gap: Int

  init(area: CGRect, gaps: LayoutGaps) {
    box = IntegerBox(area, inset: gaps.outer)
    areaMinX = Int(area.minX.rounded(.down))
    areaMaxX = Int(area.maxX.rounded(.up))
    gap = Int(gaps.inner.rounded())
    page = box.width + gap
  }

  /// The rows of a column, as high as `weights` share out its height.
  func rows(weights: [Double]) -> [(origin: Int, length: Int)] {
    IntegerBox.split(origin: box.minY, length: box.height, weights: weights, gap: gap)
  }

  /// The left edge of a column that starts `position` from the view's left edge: that share of
  /// a page, halves of a point rounded up, as `IntegerBox.split` rounds two halves.
  func left(at position: Int) -> Int {
    let doubled = 2 * position * page + StripColumns.viewWidth
    let divisor = 2 * StripColumns.viewWidth
    let floored = doubled >= 0 ? doubled / divisor : -((-doubled + divisor - 1) / divisor)
    return box.minX + floored
  }

  /// Like `left(at:)`, but a column wholly out of view is moved clear of the area: with an outer
  /// gap wider than the inner one, it would otherwise reach into the outer gap and count as
  /// partly in view.
  func left(ofColumnAt position: Int, width columnWidth: Int) -> Int {
    let left = left(at: position)
    if position >= StripColumns.viewWidth { return max(left, areaMaxX) }
    if position + columnWidth <= 0 {
      return min(left, areaMinX - width(of: columnWidth, at: position))
    }
    return left
  }

  /// The width in thousandths of the view of a column `points` wide: its share of a page.
  func columnWidth(spanning points: CGFloat) -> Int {
    Int(((points + CGFloat(gap)) * CGFloat(StripColumns.viewWidth) / CGFloat(page)).rounded())
  }

  /// The width of a column `columnWidth` wide that starts at `position`: up to where the next
  /// column starts, less the gap between them.
  func width(of columnWidth: Int, at position: Int) -> Int {
    left(at: position + columnWidth) - left(at: position) - gap
  }
}
