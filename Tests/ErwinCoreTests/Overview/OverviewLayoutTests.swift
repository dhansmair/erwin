import CoreGraphics
import Testing

@testable import ErwinCore

/// A laptop display, 1800 × 1169 with a 38-point menu bar, and a wide external display.
@Suite("OverviewLayout")
struct OverviewLayoutTests {
  private static let laptop = DisplayInfo(
    id: 1, frame: CGRect(x: 0, y: 0, width: 1800, height: 1169),
    visibleFrame: CGRect(x: 0, y: 38, width: 1800, height: 1131))
  private static let wide = DisplayInfo(
    id: 2, frame: CGRect(x: -545, y: -1440, width: 2560, height: 1440),
    visibleFrame: CGRect(x: -545, y: -1415, width: 2560, height: 1415))
  private let style = OverviewStyle()

  @Test(arguments: [laptop, wide], 1...10)
  func cardsSitInOneRowBelowTheMenuBarShapedLikeTheDisplay(display: DisplayInfo, count: Int) {
    let style = OverviewStyle(wrapAt: 0)
    let cards = OverviewLayout(display: display, count: count, style: style).cards
    #expect(cards.count == count)
    let below = CGRect(
      x: display.frame.minX, y: display.visibleFrame.minY, width: display.frame.width,
      height: display.frame.maxY - display.visibleFrame.minY)
    for card in cards {
      #expect(below.contains(card))
      #expect(abs(card.width / card.height - display.frame.width / display.frame.height) < 0.001)
      #expect(card.minY == cards[0].minY)
    }
    for (left, right) in zip(cards, cards.dropFirst()) {
      #expect(abs(right.minX - left.maxX - style.spacing) < 0.001)
    }
    let row = cards[0].union(cards[count - 1])
    #expect(abs(row.midX - below.midX) < 0.001)
    #expect(abs(row.midY - below.midY) < 0.001)
  }

  @Test func theNumberSitsBelowItsCardClearOfItsFan() {
    let layout = OverviewLayout(display: Self.laptop, count: 3, style: style)
    #expect(layout.columnScroll.viewport == nil)
    for card in layout.cards {
      let label = style.labelFrame(of: card)
      #expect(label.maxY == card.maxY + OverviewStyle.labelRoom)
      #expect(label.minY > card.maxY + OverviewStyle.overshoot.height)
      #expect(label.minX == card.minX)
      #expect(label.width == card.width)
    }
  }

  @Test func fewCardsAreHeldToAShareOfTheHeight() throws {
    let card = try #require(
      OverviewLayout(display: Self.laptop, count: 1, style: style).cards.first)
    #expect(abs(card.height - (1169 - 38) * style.heightShare) < 0.001)
  }

  @Test func noWorkspacesNoCards() {
    #expect(OverviewLayout(display: Self.laptop, count: 0, style: style).cards.isEmpty)
  }

  @Test func aMiniatureIsTheWindowScaledEvenlyToItsPlaceInTheCard() {
    let layout = OverviewLayout(display: Self.wide, count: 4, style: style)
    let card = layout.cards[2]
    let display = Self.wide.frame
    #expect(layout.miniature(of: display, in: card) == card)
    let left = CGRect(x: display.minX, y: display.minY, width: display.width / 2, height: 720)
    let miniature = layout.miniature(of: left, in: card)
    #expect(miniature.origin == card.origin)
    #expect(abs(miniature.width - card.width / 2) < 0.001)
    #expect(abs(miniature.width / miniature.height - left.width / left.height) < 0.001)
  }

  @Test func looseningShrinksAWindowAndMovesItAwayFromTheCardsCentre() {
    let layout = OverviewLayout(display: Self.laptop, count: 4, style: style)
    let card = layout.cards[0]
    let leftHalf = CGRect(x: card.minX, y: card.minY, width: card.width / 2, height: card.height)
    let loosened = layout.loosened(leftHalf, in: card)
    #expect(abs(loosened.width - leftHalf.width * style.shrink) < 0.001)
    #expect(abs(loosened.height - leftHalf.height * style.shrink) < 0.001)
    #expect(loosened.midX < leftHalf.midX, "further left")
    #expect(abs(loosened.midY - card.midY) < 0.001, "centred windows stay centred")
  }

  @Test func withoutShrinkOrSpreadTheMiniatureStays() {
    let plain = OverviewStyle(shrink: 1, spread: 1)
    let layout = OverviewLayout(display: Self.laptop, count: 2, style: plain)
    let card = layout.cards[1]
    let window = CGRect(x: card.minX + 10, y: card.minY + 20, width: 50, height: 40)
    #expect(layout.loosened(window, in: card) == window)
  }

  /// One window on the left and up to six stacked on the right stay inside the card, at the
  /// default settings and at the strongest the config allows: spread alone would push a small
  /// window at the edge out.
  @Test(arguments: [OverviewStyle(), OverviewStyle(shrink: 0.5, spread: 1.5)], 1...6)
  func loosenedWindowsStayInTheirCard(style: OverviewStyle, stacked: Int) {
    let layout = OverviewLayout(display: Self.laptop, count: 4, style: style)
    let card = layout.cards[1]
    let visible = Self.laptop.visibleFrame
    let halfWidth = visible.width / 2
    let stackHeight = visible.height / CGFloat(stacked)
    let main = CGRect(x: visible.minX, y: visible.minY, width: halfWidth, height: visible.height)
    let stack = (0..<stacked).map { index in
      CGRect(
        x: visible.midX, y: visible.minY + CGFloat(index) * stackHeight, width: halfWidth,
        height: stackHeight)
    }
    for slot in [main] + stack {
      let loosened = layout.loosened(layout.miniature(of: slot, in: card), in: card)
      #expect(card.insetBy(dx: -0.001, dy: -0.001).contains(loosened))
    }
  }
}
