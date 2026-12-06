import CoreGraphics
import Testing

@testable import ErwinCore

/// A 1000 × 600 display with five empty workspaces wrapped onto two lines: 1 and 2 above, 3 to 5
/// below.
@Suite("OverviewZoom: lines")
struct OverviewZoomLinesTests {
  private let display = DisplayInfo(
    id: 1, frame: CGRect(x: 0, y: 600, width: 1000, height: 600),
    visibleFrame: CGRect(x: 0, y: 625, width: 1000, height: 575))

  private var row: OverviewScene.Row {
    let layout = OverviewLayout(display: display, count: 5, style: OverviewStyle(wrapAt: 4))
    let cards = layout.cards.enumerated().map { index, card in
      OverviewScene.Card(number: index + 1, isCurrent: index == 0, frame: card, windows: [])
    }
    return OverviewScene.Row(display: display, cards: cards)
  }

  private func card(_ number: Int) throws -> CGRect {
    try #require(row.cards.first { $0.number == number }).frame
  }

  @Test(arguments: 1...5)
  func atZeroTheTargetCoversTheDisplayOnEitherLine(_ number: Int) throws {
    let drawn = OverviewZoom(row: row, target: number).camera(at: 0).apply(try card(number))
    #expect(drawn.isClose(to: display.frame))
  }

  @Test func atZeroTheOtherLineWaitsOffScreen() throws {
    let camera = OverviewZoom(row: row, target: 4).camera(at: 0)
    #expect(camera.apply(try card(1)).maxY < display.frame.minY)
    #expect(camera.apply(try card(3)).maxX < display.frame.minX)
    #expect(camera.apply(try card(5)).minX > display.frame.maxX)
  }
}
