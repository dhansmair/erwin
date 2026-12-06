import CoreGraphics
import Testing

@testable import ErwinCore

/// A laptop display, 1800 × 1169 with a 38-point menu bar, and a wide external display, with the
/// row wrapping past four workspaces.
@Suite("OverviewLayout: lines")
struct OverviewLayoutLinesTests {
  private static let laptop = DisplayInfo(
    id: 1, frame: CGRect(x: 0, y: 0, width: 1800, height: 1169),
    visibleFrame: CGRect(x: 0, y: 38, width: 1800, height: 1131))
  private static let wide = DisplayInfo(
    id: 2, frame: CGRect(x: -545, y: -1440, width: 2560, height: 1440),
    visibleFrame: CGRect(x: -545, y: -1415, width: 2560, height: 1415))
  private let style = OverviewStyle(wrapAt: 4)

  @Test(arguments: [
    (1, [1]), (4, [4]), (5, [2, 3]), (6, [3, 3]), (7, [3, 4]), (8, [4, 4]), (9, [3, 3, 3]),
    (10, [3, 3, 4]), (11, [3, 4, 4]), (12, [4, 4, 4]), (13, [3, 3, 3, 4]),
  ])
  func aRowWrapsPastFourOntoEvenLinesTheShorterFirst(count: Int, lengths: [Int]) {
    let lines = OverviewLayout.lines(count: count, wrapAt: 4)
    #expect(lines.map(\.count) == lengths)
    #expect(lines.first?.lowerBound == 0)
    #expect(lines.last?.upperBound == count)
    for (upper, lower) in zip(lines, lines.dropFirst()) {
      #expect(upper.upperBound == lower.lowerBound)
    }
  }

  @Test(arguments: [1, 5, 12])
  func wrappingAtNothingKeepsOneLine(count: Int) {
    #expect(OverviewLayout.lines(count: count, wrapAt: 0) == [0..<count])
  }

  @Test func wrappingAtOneGivesAColumn() {
    #expect(OverviewLayout.lines(count: 3, wrapAt: 1) == [0..<1, 1..<2, 2..<3])
  }

  @Test func noCardsNoLines() {
    #expect(OverviewLayout.lines(count: 0, wrapAt: 4).isEmpty)
  }

  @Test(arguments: [laptop, wide], 5...12)
  func eachLineIsCentredAndTheLinesTooBelowTheMenuBar(display: DisplayInfo, count: Int) {
    let cards = OverviewLayout(display: display, count: count, style: style).cards
    #expect(cards.count == count)
    let below = CGRect(
      x: display.frame.minX, y: display.visibleFrame.minY, width: display.frame.width,
      height: display.frame.maxY - display.visibleFrame.minY)
    let lines = OverviewLayout.lines(count: count, wrapAt: 4).map { cards[$0] }
    for line in lines {
      let span = line[line.startIndex].union(line[line.endIndex - 1])
      #expect(abs(span.midX - below.midX) < 0.001)
      for card in line {
        #expect(below.contains(card))
        #expect(card.minY == line[line.startIndex].minY)
        #expect(abs(card.width / card.height - display.frame.width / display.frame.height) < 0.001)
      }
      for (left, right) in zip(line, line.dropFirst()) {
        #expect(abs(right.minX - left.maxX - style.spacing) < 0.001)
      }
    }
    for (upper, lower) in zip(lines, lines.dropFirst()) {
      let gap = lower[lower.startIndex].minY - upper[upper.startIndex].maxY
      #expect(
        abs(gap - style.spacing - OverviewStyle.labelRoom - OverviewStyle.overshoot.height) < 0.001)
    }
    let all = cards.reduce(cards[0]) { $0.union($1) }
    #expect(abs(all.midY - below.midY) < 0.001)
    #expect(all.maxY + OverviewStyle.labelRoom <= below.maxY)
  }

  @Test(arguments: [laptop, wide])
  func eightWrappedCardsAreLargerThanEightOnOneLine(display: DisplayInfo) throws {
    let wrapped = try #require(OverviewLayout(display: display, count: 8, style: style).cards.first)
    let oneLine = try #require(
      OverviewLayout(display: display, count: 8, style: OverviewStyle(wrapAt: 0)).cards.first)
    #expect(wrapped.width > oneLine.width * 2)
  }

  @Test(arguments: [laptop, wide], 1...4)
  func upToFourCardsLieAsWithoutWrapping(display: DisplayInfo, count: Int) {
    #expect(
      OverviewLayout(display: display, count: count, style: style).cards
        == OverviewLayout(display: display, count: count, style: OverviewStyle(wrapAt: 0)).cards)
  }
}
