import CoreGraphics
import Testing

@testable import ErwinCore

/// A laptop display, 1800 × 1169 with a 38-point menu bar, its six workspaces in a column that
/// shows three.
@Suite("OverviewColumnScroll")
struct OverviewColumnScrollTests {
  private static let laptop = DisplayInfo(
    id: 1, frame: CGRect(x: 0, y: 0, width: 1800, height: 1169),
    visibleFrame: CGRect(x: 0, y: 38, width: 1800, height: 1131))

  private static func layout(count: Int = 6, columnLength: Int = 3) -> OverviewLayout {
    OverviewLayout(
      display: laptop, count: count,
      style: OverviewStyle(axis: .vertical, columnLength: columnLength))
  }

  private let layout = Self.layout()
  private var scroll: OverviewColumnScroll { layout.columnScroll }
  private var pitch: CGFloat { layout.cards[1].minY - layout.cards[0].minY }

  /// The border's card in the middle, the column stopping at either end; between two cards, part
  /// of the way, so it follows the fingers. Past either end, as a swipe going round has it, it
  /// stays at that end.
  @Test(arguments: [
    (-0.4, 0.0), (0, 0), (1, 0), (1.5, 0.5), (2, 1), (2.25, 1.25), (3, 2), (4, 3), (5, 3),
    (5.4, 3),
  ])
  func theBordersCardStaysInTheMiddleUntilAnEnd(position: Double, cards: Double) {
    #expect(abs(scroll.offset(at: position) - CGFloat(cards) * pitch) < 0.001)
  }

  /// Past halfway round from one end to the other, the border is drawn coming in at the other
  /// end's card (`OverviewScene.Row.highlight`): the column is there with it.
  @Test(arguments: [(5.6, 0.0), (6.0, 0.0), (6.4, 0.0), (-0.6, 3.0), (-1.0, 3.0), (11.6, 0.0)])
  func goingRoundTheColumnIsWhereTheBorderIsDrawn(position: Double, cards: Double) {
    #expect(abs(scroll.offset(at: position) - CGFloat(cards) * pitch) < 0.001)
  }

  @Test(arguments: 0...5)
  func theBordersCardIsInTheViewport(index: Int) throws {
    let viewport = try #require(scroll.viewport)
    let offset = scroll.offset(at: Double(index))
    #expect(viewport.contains(layout.cards[index].offsetBy(dx: 0, dy: -offset)))
  }

  @Test(arguments: [(3, 3), (3, 4), (2, 6)])
  func aColumnThatFitsDoesntScroll(count: Int, columnLength: Int) {
    let scroll = Self.layout(count: count, columnLength: columnLength).columnScroll
    #expect(scroll.viewport == nil)
    #expect(scroll.offset(at: Double(count - 1)) == 0)
    #expect(scroll.offset(showing: count - 1, from: 0) == 0)
  }

  @Test func theHorizontalAxisDoesntScroll() {
    let layout = OverviewLayout(display: Self.laptop, count: 12, style: OverviewStyle())
    #expect(layout.columnScroll.offset(at: 11) == 0)
  }

  /// Closing into a card in view leaves the column where it is; into one out of view, it moves
  /// to show it.
  @Test(arguments: [
    (0, 0.0, 0.0), (2, 0, 0), (3, 0, 2), (1, 2, 0), (2, 2, 2), (4, 2, 2), (5, 2, 3),
  ])
  func closingIntoACardMovesTheColumnOnlyIfItIsOutOfView(index: Int, from: Double, moved: Double) {
    let offset = scroll.offset(showing: index, from: CGFloat(from) * pitch)
    #expect(abs(offset - CGFloat(moved) * pitch) < 0.001)
  }
}
