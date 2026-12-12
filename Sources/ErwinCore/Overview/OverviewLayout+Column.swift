import CoreGraphics

extension OverviewLayout {
  /// The cards on the vertical axis: one column, top to bottom, its numbers on the left, centred
  /// in the area. The cards are as large as `columnLength` of them fit down the area, with the
  /// slivers past the ends when there are more.
  struct Column {
    let cards: [CGRect]
    let scroll: OverviewColumnScroll

    init(count: Int, in area: CGRect, on display: DisplayInfo, style: OverviewStyle) {
      guard count > 0, display.frame.width > 0, display.frame.height > 0 else {
        cards = []
        scroll = OverviewColumnScroll()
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
      let left = area.midX - (OverviewStyle.sideLabelRoom + size.width) / 2
      cards = (0..<count).map { index in
        CGRect(
          x: left + OverviewStyle.sideLabelRoom, y: firstY + CGFloat(index) * (size.height + gap),
          width: size.width, height: size.height)
      }
      scroll =
        scrolls
        ? OverviewColumnScroll(
          viewport: CGRect(
            x: area.minX + style.margin, y: top, width: area.width - 2 * style.margin,
            height: shownHeight + ends),
          pitch: size.height + gap, shown: shown, count: count)
        : OverviewColumnScroll()
    }

    /// As tall as `down` allows, as the card and its number fit across the area within the
    /// margins, and as `heightShare` allows; shaped like the display.
    private static func cardSize(
      down: CGFloat, in area: CGRect, aspect: CGFloat, style: OverviewStyle
    ) -> CGSize {
      let across =
        area.width - 2 * style.margin - OverviewStyle.sideLabelRoom - OverviewStyle.overshoot.width
      let width = max(1, min(across, down * aspect, area.height * style.heightShare * aspect))
      return CGSize(width: width, height: width / aspect)
    }
  }
}
