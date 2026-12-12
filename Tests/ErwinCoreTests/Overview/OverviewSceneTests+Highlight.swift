import CoreGraphics
import Testing

@testable import ErwinCore

/// Five cards 100 wide, 50 apart, on two lines: 1 and 2 above, 3 to 5 below; the second current.
@Suite("OverviewScene: the highlight")
struct OverviewSceneHighlightTests {
  private let display = DisplayInfo(
    id: 1, frame: CGRect(x: 0, y: 0, width: 1000, height: 600),
    visibleFrame: CGRect(x: 0, y: 25, width: 1000, height: 575))

  private static let frames = [
    CGRect(x: 175, y: 100, width: 100, height: 60), CGRect(x: 325, y: 100, width: 100, height: 60),
    CGRect(x: 100, y: 300, width: 100, height: 60), CGRect(x: 250, y: 300, width: 100, height: 60),
    CGRect(x: 400, y: 300, width: 100, height: 60),
  ]

  /// The first `count` cards, on one line or on the two above.
  private func row(count: Int = 5, current: Int = 1, isWrapped: Bool = true)
    -> OverviewScene.Row
  {
    let cards = (0..<count).map { index in
      OverviewScene.Card(
        number: index + 1, isCurrent: index == current, frame: Self.frames[index], windows: [])
    }
    let lines = isWrapped && count > 2 ? [0..<2, 2..<count] : [0..<count]
    return OverviewScene.Row(display: display, cards: cards, lines: lines)
  }

  private func frame(_ index: Int, slidBy share: CGFloat = 0) -> CGRect {
    Self.frames[index].offsetBy(dx: 100 * share, dy: 0)
  }

  @Test func withoutAPositionItIsAroundTheCurrentCard() {
    #expect(row().highlight(at: nil) == OverviewHighlight(frame: frame(1)))
  }

  @Test(arguments: [(2.0, 100.0), (3.5, 325.0), (2.25, 137.5)])
  func onALineItIsACardOrBetweenTwo(_ position: Double, _ left: Double) {
    #expect(
      row().highlight(at: position)
        == OverviewHighlight(frame: CGRect(x: left, y: 300, width: 100, height: 60)))
  }

  /// From the end of a line it slides on past it, gone halfway, and comes in to the next card;
  /// past the last card comes the first, either way round.
  @Test(arguments: [
    (1.25, 1, 0.25, 0.5), (1.5, 2, -0.5, 0.0), (1.75, 2, -0.25, 0.5),
    (4.25, 4, 0.25, 0.5), (4.75, 0, -0.25, 0.5), (-0.25, 0, -0.25, 0.5), (5.0, 0, 0, 1),
    (-0.75, 4, 0.25, 0.5),
  ])
  func betweenLinesItSlidesOutAndIn(
    _ position: Double, _ card: Int, _ share: Double, _ opacity: Double
  ) throws {
    let highlight = try #require(row().highlight(at: position))
    #expect(highlight.frame.isClose(to: frame(card, slidBy: share)))
    #expect(abs(highlight.opacity - opacity) < 1e-9)
  }

  @Test func onOneLineItGoesRoundTheSameWay() throws {
    let highlight = try #require(row(isWrapped: false).highlight(at: 4.25))
    #expect(highlight.frame.isClose(to: frame(4, slidBy: 0.25)))
    #expect(row(isWrapped: false).highlight(at: 3.5)?.opacity == 1)
  }

  @Test func aRowOfOneCardHasItsCard() {
    #expect(row(count: 1, current: 0).highlight(at: 0.4) == OverviewHighlight(frame: frame(0)))
  }

  @Test func aCardsPositionIsItsPlaceInTheRow() {
    #expect(row().position(ofCard: 3) == 2)
    #expect(row().position(ofCard: 9) == nil)
  }

  @Test func aRowOfNoCardsHasNone() {
    #expect(row(count: 0).highlight(at: nil) == nil)
  }

  // MARK: - Moving to the current card

  @Test(arguments: [(2, 4), (4, 2), (0, 1), (1, 0)])
  func alongALineItGlides(from: Int, current: Int) {
    #expect(row(current: current).highlightMove(from: Double(from)) == .glide)
  }

  /// To the next card across a break, or round from the last to the first, it hops the way a
  /// swipe goes; back, the other way.
  @Test(arguments: [(1, 2, 0.5), (4, 0, 0.5), (2, 1, -0.5), (0, 4, -0.5)])
  func toTheNeighbourOnAnotherLineItHopsAsASwipeDoes(from: Int, current: Int, way: CGFloat) {
    #expect(
      row(current: current).highlightMove(from: Double(from))
        == .hop(
          leaving: OverviewHighlight(frame: frame(from, slidBy: way), opacity: 0),
          arriving: OverviewHighlight(frame: frame(current, slidBy: -way), opacity: 0)))
  }

  @Test func furtherToAnotherLineItFadesOutAndInWhereItIs() {
    #expect(
      row(current: 3).highlightMove(from: 0)
        == .hop(
          leaving: OverviewHighlight(frame: frame(0), opacity: 0),
          arriving: OverviewHighlight(frame: frame(3), opacity: 0)))
  }

  /// A selected card is a target as the current one is: from the current card (1) to card 3,
  /// on the other line, it fades out and in; to card 0, beside it, it glides.
  @Test func toASelectedCardItMovesAsToTheCurrentOne() {
    #expect(
      row().highlightMove(from: 1, to: 3)
        == .hop(
          leaving: OverviewHighlight(frame: frame(1), opacity: 0),
          arriving: OverviewHighlight(frame: frame(3), opacity: 0)))
    #expect(row().highlightMove(from: 1, to: 0) == .glide)
  }

  /// A swipe left it part of the way out of the last card: it goes on round to the first, or
  /// back.
  @Test func fromWhereASwipeLeftItItGoesOnOrBack() {
    #expect(row(current: 0).highlightMove(from: 4.3) != .glide)
    #expect(row(current: 4).highlightMove(from: 4.3) == .glide)
    #expect(row(current: 4).highlightMove(from: 4.7) != .glide)
  }

  /// A swipe past the last card goes round to the first; a command or a click from the last
  /// card to the first, on one line, glides back along it.
  @Test func onOneLineOnlyASwipeGoesRound() {
    #expect(row(current: 0, isWrapped: false).highlightMove(from: 4.3) != .glide)
    #expect(row(current: 4, isWrapped: false).highlightMove(from: -0.3) != .glide)
    #expect(row(current: 0, isWrapped: false).highlightMove(from: 4) == .glide)
    #expect(row(current: 4, isWrapped: false).highlightMove(from: 0) == .glide)
    #expect(row(current: 3, isWrapped: false).highlightMove(from: 0) == .glide)
  }

  /// Two cards are each other's neighbours both ways; between them it glides.
  @Test(arguments: [(0, 1), (1, 0)])
  func betweenTwoCardsItGlides(from: Int, current: Int) {
    #expect(row(count: 2, current: current).highlightMove(from: Double(from)) == .glide)
  }

  // MARK: - Down a column

  /// Three cards 100 × 60, 40 apart, one above the other, on the vertical axis.
  private func column(current: Int = 0) -> OverviewScene.Row {
    let cards = (0..<3).map { index in
      OverviewScene.Card(
        number: index + 1, isCurrent: index == current,
        frame: CGRect(x: 400, y: 50 + 100 * CGFloat(index), width: 100, height: 60), windows: [])
    }
    return OverviewScene.Row(display: display, cards: cards, lines: [0..<3], axis: .vertical)
  }

  @Test func downAColumnItGlidesBetweenTwoCards() {
    #expect(
      column().highlight(at: 0.5)
        == OverviewHighlight(frame: CGRect(x: 400, y: 100, width: 100, height: 60)))
    #expect(column(current: 2).highlightMove(from: 0) == .glide)
  }

  /// Past the last card it slides on down, gone halfway, and comes in from above at the first.
  @Test(arguments: [(2.25, 2, 0.25, 0.5), (2.75, 0, -0.25, 0.5), (-0.25, 0, -0.25, 0.5)])
  func pastTheEndOfAColumnItSlidesDownAndInFromAbove(
    _ position: Double, _ card: Int, _ share: Double, _ opacity: Double
  ) throws {
    let highlight = try #require(column().highlight(at: position))
    let frame = column().cards[card].frame
    #expect(highlight.frame.isClose(to: frame.offsetBy(dx: 0, dy: 60 * share)))
    #expect(abs(highlight.opacity - opacity) < 1e-9)
  }

  @Test func roundFromTheLastCardOfAColumnItHopsDownAndInFromAbove() {
    let column = column(current: 0)
    #expect(
      column.highlightMove(from: 2.3)
        == .hop(
          leaving: OverviewHighlight(
            frame: column.cards[2].frame.offsetBy(dx: 0, dy: 30), opacity: 0),
          arriving: OverviewHighlight(
            frame: column.cards[0].frame.offsetBy(dx: 0, dy: -30), opacity: 0)))
  }

  @Test func aRowOfNoCardsHasNoLines() {
    #expect(OverviewScene.Row(display: display, cards: []).lines.isEmpty)
  }
}
