import CoreGraphics

/// Where the overview puts things on one display: a row of cards, one per workspace, each a
/// miniature of the whole display, centred below the menu bar; and each window in its card.
package struct OverviewLayout: Equatable, Sendable {
  package let display: DisplayInfo
  package let style: OverviewStyle
  /// The cards from left to right, in Accessibility coordinates.
  package let cards: [CGRect]

  package init(display: DisplayInfo, count: Int, style: OverviewStyle) {
    self.display = display
    self.style = style
    cards = Self.cards(count: count, on: display, style: style)
  }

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

  /// The display below the menu bar holds the row; the Dock is covered.
  private static func cards(count: Int, on display: DisplayInfo, style: OverviewStyle) -> [CGRect] {
    guard count > 0, display.frame.width > 0, display.frame.height > 0 else { return [] }
    let area = CGRect(
      x: display.frame.minX, y: display.visibleFrame.minY, width: display.frame.width,
      height: display.frame.maxY - display.visibleFrame.minY)
    let aspect = display.frame.width / display.frame.height
    let slots = CGFloat(count)
    let fitting = (area.width - 2 * style.margin - style.spacing * (slots - 1)) / slots
    let width = max(1, min(fitting, area.height * style.heightShare * aspect))
    let height = width / aspect
    let rowWidth = width * slots + style.spacing * (slots - 1)
    let left = area.midX - rowWidth / 2
    return (0..<count).map { index in
      CGRect(
        x: left + CGFloat(index) * (width + style.spacing), y: area.midY - height / 2,
        width: width, height: height)
    }
  }
}
