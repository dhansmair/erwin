import CoreGraphics

extension OverviewLayout {
  /// The cards on the vertical axis: one column, top to bottom, centred in the area, within the
  /// side margins that hold their labels. The cards are as large as `columnLength` of them fit
  /// down the area, with the slivers past the ends when there are more.
  struct Column {
    let cards: [CGRect]
    let scroll: OverviewColumnScroll
    /// How far beside its card a workspace with a view shows its windows out of view: out to the
    /// side margins, its fans' overshoot within them.
    let reach: CGFloat

    init(count: Int, in area: CGRect, on display: DisplayInfo, style: OverviewStyle) {
      guard count > 0, display.frame.width > 0, display.frame.height > 0 else {
        cards = []
        scroll = OverviewColumnScroll()
        reach = 0
        return
      }
      let shown = max(1, min(count, style.columnLength))
      let scrolls = count > shown
      // The fans reach further up and down than across: cards in a column stand further apart.
      let gap = style.spacing + OverviewStyle.overshoot.height
      let ends = scrolls ? 2 * (gap + OverviewStyle.peek) : 0
      let down = (area.height - 2 * style.margin - ends - gap * CGFloat(shown - 1)) / CGFloat(shown)
      let size = Self.cardSize(
        down: down, in: area, aspect: display.frame.width / display.frame.height, style: style)
      let shownHeight = size.height * CGFloat(shown) + gap * CGFloat(shown - 1)
      let top = area.midY - (shownHeight + ends) / 2
      let firstY = top + ends / 2
      let left = area.midX - size.width / 2
      cards = (0..<count).map { index in
        CGRect(
          x: left, y: firstY + CGFloat(index) * (size.height + gap), width: size.width,
          height: size.height)
      }
      reach = max(0, left - area.minX - Self.side(style))
      scroll =
        scrolls
        ? OverviewColumnScroll(
          viewport: CGRect(
            x: area.minX, y: top, width: area.width, height: shownHeight + ends),
          pitch: size.height + gap, shown: shown, count: count)
        : OverviewColumnScroll()
    }

    /// What a side margin and a fan's overshoot take beside the card.
    private static func side(_ style: OverviewStyle) -> CGFloat {
      style.sideMargin + OverviewStyle.overshoot.width
    }

    /// As tall as `down` allows, as the card, centred, fits across the area within the side
    /// margins, and as `heightShare` allows; shaped like the display.
    private static func cardSize(
      down: CGFloat, in area: CGRect, aspect: CGFloat, style: OverviewStyle
    ) -> CGSize {
      let across = area.width - 2 * side(style)
      let width = max(1, min(across, down * aspect, area.height * style.heightShare * aspect))
      return CGSize(width: width, height: width / aspect)
    }
  }
}
