import CoreGraphics

/// Where the overview puts things on one display: a row of cards, one per workspace, each a
/// miniature of the whole display, centred below the menu bar, wrapped onto several lines past
/// `wrapAt` cards, or on the vertical axis one column; and each window in its card.
package struct OverviewLayout: Equatable, Sendable {
  package let display: DisplayInfo
  package let style: OverviewStyle
  /// The cards in the row's order, line by line, in Accessibility coordinates. A column that
  /// scrolls has them all where they are before it scrolls, the later ones past `viewport`.
  package let cards: [CGRect]
  /// The runs of cards the highlight glides along, top to bottom: the lines, or the one column.
  package let lines: [Range<Int>]
  /// How a column of more than `columnLength` cards scrolls; nothing scrolls on the horizontal
  /// axis.
  package let columnScroll: OverviewColumnScroll
  /// How far beside its card a workspace with a view shows its windows out of view; 0 on the
  /// horizontal axis, where the cards stand too close.
  package let reach: CGFloat

  package init(display: DisplayInfo, count: Int, style: OverviewStyle) {
    self.display = display
    self.style = style
    let area = Self.area(on: display)
    switch style.axis {
    case .horizontal:
      lines = Self.lines(count: count, wrapAt: style.wrapAt)
      cards = Self.cards(lines: lines, in: area, on: display, style: style)
      columnScroll = OverviewColumnScroll()
      reach = 0
    case .vertical:
      lines = Self.lines(count: count, wrapAt: 0)
      let column = Column(count: count, in: area, on: display, style: style)
      cards = column.cards
      columnScroll = column.scroll
      reach = column.reach
    }
  }

  /// Whether `workspace`'s card shows its windows out of view beside it: it has a view, and the
  /// column leaves room beside the card.
  package func showsWhole(_ workspace: Workspace) -> Bool {
    reach > 0 && workspace.scrolls
  }

  /// The part of the display a column of more than `columnLength` cards is seen through: the
  /// cards it shows and a sliver of the one past either end. Nil when every card is in view.
  package var viewport: CGRect? { columnScroll.viewport }

  /// `frame`, a window's frame on the display, at the same place in `card`, scaled evenly.
  package func miniature(of frame: CGRect, in card: CGRect) -> CGRect {
    let scale = card.width / display.frame.width
    return CGRect(
      x: card.minX + (frame.minX - display.frame.minX) * scale,
      y: card.minY + (frame.minY - display.frame.minY) * scale,
      width: frame.width * scale, height: frame.height * scale)
  }

  /// `miniature` shrunk around its own centre and moved away from the card's centre, so the
  /// windows of a card stand a little apart; moved back in where that would take it past the
  /// card's edge (a small window at the edge, such as one of three stacked).
  package func loosened(_ miniature: CGRect, in card: CGRect) -> CGRect {
    let width = min(miniature.width * style.shrink, card.width)
    let height = min(miniature.height * style.shrink, card.height)
    let midX = card.midX + (miniature.midX - card.midX) * style.spread
    let midY = card.midY + (miniature.midY - card.midY) * style.spread
    return CGRect(
      x: min(max(midX - width / 2, card.minX), card.maxX - width),
      y: min(max(midY - height / 2, card.minY), card.maxY - height), width: width, height: height)
  }

  /// `miniature` shrunk around its own centre and moved away from the card's middle only up or
  /// down: a window of a workspace with a view, which rests at the same place across wherever the
  /// view is, so it may reach past the card's sides.
  package func loosenedAcrossInPlace(_ miniature: CGRect, in card: CGRect) -> CGRect {
    let width = miniature.width * style.shrink
    let height = min(miniature.height * style.shrink, card.height)
    let midY = card.midY + (miniature.midY - card.midY) * style.spread
    return CGRect(
      x: miniature.midX - width / 2,
      y: min(max(midY - height / 2, card.minY), card.maxY - height), width: width, height: height)
  }

  /// The cards of each line, top to bottom: `count` cards on as few lines of at most `wrapAt` as
  /// they fit, shared out as evenly as they go, the shorter lines first. `wrapAt` 0 keeps them on
  /// one line.
  package static func lines(count: Int, wrapAt: Int) -> [Range<Int>] {
    guard count > 0 else { return [] }
    let lineCount = wrapAt > 0 ? (count + wrapAt - 1) / wrapAt : 1
    let shorter = count / lineCount
    let longerCount = count % lineCount
    var start = 0
    return (0..<lineCount).map { line in
      let length = line < lineCount - longerCount ? shorter : shorter + 1
      defer { start += length }
      return start..<(start + length)
    }
  }

  /// The display below the menu bar; the Dock is covered.
  private static func area(on display: DisplayInfo) -> CGRect {
    CGRect(
      x: display.frame.minX, y: display.visibleFrame.minY, width: display.frame.width,
      height: display.frame.maxY - display.visibleFrame.minY)
  }

  /// The area holds the lines, each centred, and the lines together are centred too.
  private static func cards(
    lines: [Range<Int>], in area: CGRect, on display: DisplayInfo, style: OverviewStyle
  ) -> [CGRect] {
    guard !lines.isEmpty, display.frame.width > 0, display.frame.height > 0 else { return [] }
    let size = cardSize(
      lines: lines, in: area, aspect: display.frame.width / display.frame.height, style: style)
    let lineSpacing = style.spacing + OverviewStyle.labelRoom + OverviewStyle.overshoot.height
    let linesHeight = size.height * CGFloat(lines.count) + lineSpacing * CGFloat(lines.count - 1)
    let top = area.midY - linesHeight / 2
    return lines.enumerated().flatMap { lineIndex, line in
      let lineWidth = size.width * CGFloat(line.count) + style.spacing * CGFloat(line.count - 1)
      let left = area.midX - lineWidth / 2
      let minY = top + CGFloat(lineIndex) * (size.height + lineSpacing)
      return (0..<line.count).map { place in
        CGRect(
          x: left + CGFloat(place) * (size.width + style.spacing), y: minY,
          width: size.width, height: size.height)
      }
    }
  }

  /// As large as the longest line fits across the area within the margins, as all the lines fit
  /// down it with the last one's number, and as `heightShare` allows; shaped like the display.
  private static func cardSize(
    lines: [Range<Int>], in area: CGRect, aspect: CGFloat, style: OverviewStyle
  ) -> CGSize {
    let columns = CGFloat(lines.map(\.count).max() ?? 1)
    let lineCount = CGFloat(lines.count)
    let across = (area.width - 2 * style.margin - style.spacing * (columns - 1)) / columns
    let down =
      (area.height - 2 * style.margin - OverviewStyle.labelRoom
        - (style.spacing + OverviewStyle.labelRoom + OverviewStyle.overshoot.height)
          * (lineCount - 1))
      / lineCount
    let width = max(1, min(across, down * aspect, area.height * style.heightShare * aspect))
    return CGSize(width: width, height: width / aspect)
  }
}
