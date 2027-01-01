import CoreGraphics
import Testing

@testable import ErwinCore

/// A laptop display, 1800 × 1169 with a 38-point menu bar, and a wide external display, with the
/// workspaces one above the other.
@Suite("OverviewLayout: column")
struct OverviewLayoutColumnTests {
  private static let laptop = DisplayInfo(
    id: 1, frame: CGRect(x: 0, y: 0, width: 1800, height: 1169),
    visibleFrame: CGRect(x: 0, y: 38, width: 1800, height: 1131))
  private static let wide = DisplayInfo(
    id: 2, frame: CGRect(x: -545, y: -1440, width: 2560, height: 1440),
    visibleFrame: CGRect(x: -545, y: -1415, width: 2560, height: 1415))

  private static func below(_ display: DisplayInfo) -> CGRect {
    CGRect(
      x: display.frame.minX, y: display.visibleFrame.minY, width: display.frame.width,
      height: display.frame.maxY - display.visibleFrame.minY)
  }

  private static func layout(
    _ display: DisplayInfo, count: Int, columnLength: Int, names: [Int: String] = [:]
  )
    -> OverviewLayout
  {
    OverviewLayout(
      display: display, count: count,
      style: OverviewStyle(wrapAt: 2, axis: .vertical, columnLength: columnLength, names: names))
  }

  @Test(arguments: [laptop, wide], [(1, 3), (3, 3), (4, 3), (6, 3), (9, 3), (5, 1), (4, 6)])
  func theCardsStackTopToBottomClearOfEachOthersFans(
    display: DisplayInfo, sizes: (count: Int, columnLength: Int)
  ) {
    let layout = Self.layout(display, count: sizes.count, columnLength: sizes.columnLength)
    let cards = layout.cards
    #expect(cards.count == sizes.count)
    #expect(layout.lines == [0..<sizes.count], "one column, whatever wrapAt says")
    let overshoot = OverviewStyle.overshoot
    for card in cards {
      #expect(card.minX == cards[0].minX)
      #expect(abs(card.width / card.height - display.frame.width / display.frame.height) < 0.001)
    }
    for (upper, lower) in zip(cards, cards.dropFirst()) {
      #expect(upper.maxY + overshoot.height < lower.minY - overshoot.height)
    }
  }

  @Test(arguments: [laptop, wide], [(4, 3), (6, 3), (12, 3), (2, 1), (8, 5)])
  func aLongColumnShowsItsFirstCardsThroughAViewportAcrossTheAreaWithinTheMarginsDown(
    display: DisplayInfo, sizes: (count: Int, columnLength: Int)
  ) throws {
    let layout = Self.layout(display, count: sizes.count, columnLength: sizes.columnLength)
    let viewport = try #require(layout.columnScroll.viewport)
    let style = layout.style
    let overshoot = OverviewStyle.overshoot
    let below = Self.below(display)
    #expect(below.insetBy(dx: 0, dy: style.margin).contains(viewport))
    #expect(viewport.minX == below.minX && viewport.maxX == below.maxX)
    for card in layout.cards.prefix(sizes.columnLength) {
      #expect(viewport.contains(card.insetBy(dx: -overshoot.width, dy: -overshoot.height)))
    }
    let next = layout.cards[sizes.columnLength]
    #expect(
      abs(viewport.maxY - next.minY - OverviewStyle.peek) < 0.001, "a sliver of the next card shows"
    )
    #expect(abs(viewport.midY - Self.below(display).midY) < 0.001)
  }

  @Test(arguments: [laptop, wide], [(1, 3), (3, 3), (4, 4), (4, 12)])
  func aColumnThatFitsHasNoViewportAndIsCentred(
    display: DisplayInfo, sizes: (count: Int, columnLength: Int)
  ) {
    let layout = Self.layout(display, count: sizes.count, columnLength: sizes.columnLength)
    #expect(layout.columnScroll.viewport == nil)
    let below = Self.below(display)
    let column = layout.cards[0].union(layout.cards[sizes.count - 1])
    #expect(below.insetBy(dx: layout.style.margin, dy: layout.style.margin).contains(column))
    #expect(abs(column.midY - below.midY) < 0.001)
    #expect(abs(column.midX - below.midX) < 0.001)
  }

  @Test(arguments: [laptop, wide], [1, 2, 3, 5])
  func aStripReachesOutToTheSideMarginsItsFanWithinThem(display: DisplayInfo, columnLength: Int) {
    let layout = Self.layout(display, count: 3, columnLength: columnLength)
    let below = Self.below(display)
    let side = layout.style.sideMargin + OverviewStyle.overshoot.width
    #expect(layout.reach > 0)
    for card in layout.cards {
      let reach = card.insetBy(dx: -layout.reach, dy: 0)
      #expect(abs(reach.minX - (below.minX + side)) < 0.001)
      #expect(abs(reach.maxX - (below.maxX - side)) < 0.001)
    }
  }

  @Test(arguments: [
    ([:], 70), ([1: "📬"], 70), ([1: "Web", 2: "Browser"], 102), ([1: "📬📬"], 76), ([1: "📬📬📬📬"], 120),
    ([1: "A name of thirty characters, ok"], 160),
  ])
  func theSideMarginsGrowWithTheLongestName(names: [Int: String], margin: Double) {
    #expect(OverviewStyle(names: names).sideMargin == margin)
  }

  @Test func aLongNameKeepsAStripOutOfTheWiderMargin() {
    let plain = Self.layout(Self.laptop, count: 3, columnLength: 3)
    let named = Self.layout(Self.laptop, count: 3, columnLength: 3, names: [2: "Browser"])
    #expect(named.cards == plain.cards)
    #expect(abs(plain.reach - named.reach - 32) < 0.001)
  }

  @Test(arguments: [laptop, wide], [[:], [1: "Browser"]])
  func theLabelSitsInTheLeftMarginCentredOnItsCard(display: DisplayInfo, names: [Int: String]) {
    let layout = Self.layout(display, count: 3, columnLength: 3, names: names)
    let below = Self.below(display)
    for card in layout.cards {
      let label = layout.style.labelFrame(of: card, reach: layout.reach)
      #expect(label.minX >= below.minX)
      #expect(label.maxX <= below.minX + layout.style.sideMargin)
      #expect(abs(label.midY - card.midY) < 0.001)
    }
  }

  @Test(arguments: [(LayoutKind.strip, true), (.tall, false)])
  func withRoomBesideTheCardsOnlyAStripShowsWhole(layout kind: LayoutKind, showsWhole: Bool) {
    let layout = Self.layout(Self.laptop, count: 3, columnLength: 3)
    #expect(layout.showsWhole(Workspace(layout: kind)) == showsWhole)
  }

  @Test func withNoRoomBesideTheCardsAStripShowsOnlyItsView() {
    let narrow = DisplayInfo(
      id: 3, frame: CGRect(x: 0, y: 0, width: 300, height: 1000),
      visibleFrame: CGRect(x: 0, y: 38, width: 300, height: 962))
    let layout = Self.layout(narrow, count: 1, columnLength: 1)
    #expect(layout.reach == 0)
    #expect(!layout.showsWhole(Workspace(layout: .strip)))
  }

  @Test func theHorizontalAxisReachesNowhere() {
    let layout = OverviewLayout(display: Self.laptop, count: 3, style: OverviewStyle())
    #expect(layout.reach == 0)
  }

  @Test func noWorkspacesNoCards() {
    let layout = Self.layout(Self.laptop, count: 0, columnLength: 3)
    #expect(layout.cards.isEmpty)
    #expect(layout.columnScroll.viewport == nil)
  }
}
