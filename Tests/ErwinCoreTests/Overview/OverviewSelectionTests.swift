import CoreGraphics
import Testing

@testable import ErwinCore

/// Two displays side by side, 1000 × 600 each: the laptop with workspaces 1 (current), 2 and 3,
/// the external display with 4 (current) and 5. No windows.
@Suite("OverviewSelection")
struct OverviewSelectionTests {
  private let laptop = DisplayInfo(
    id: 1, key: DisplayKey("laptop"), frame: CGRect(x: 0, y: 0, width: 1000, height: 600),
    visibleFrame: CGRect(x: 0, y: 25, width: 1000, height: 575))
  private let external = DisplayInfo(
    id: 2, key: DisplayKey("external"), frame: CGRect(x: 1000, y: 0, width: 1000, height: 600),
    visibleFrame: CGRect(x: 1000, y: 25, width: 1000, height: 575))

  private func scene(current: Int = 0) -> OverviewScene {
    var rows = DisplayRows(keys: [laptop.key, external.key], configured: [[1, 2, 3], [4, 5]])
    _ = rows[0].select(current)
    return OverviewScene(
      rows: rows, displays: DisplayArrangement.sided([laptop, external]), gaps: LayoutGaps(),
      style: OverviewStyle(), stackingOrder: [], windows: { _ in nil })
  }

  private func frame(_ number: Int) throws -> CGRect {
    try #require(scene().rows.flatMap(\.cards).first { $0.number == number }).frame
  }

  private func middle(_ number: Int) throws -> CGPoint {
    let frame = try frame(number)
    return CGPoint(x: frame.midX, y: frame.midY)
  }

  /// Resting on card 2 when the overview opened.
  private func selection() throws -> OverviewSelection {
    OverviewSelection(scene: scene(), anchor: try middle(2))
  }

  @Test(arguments: [(23.9, nil), (24.0, 2)] as [(Double, Int?)])
  func onlyAClearMoveSelects(distance: Double, selected: Int?) throws {
    var selection = try selection()
    let start = try middle(2)

    _ = selection.move(to: CGPoint(x: start.x + distance, y: start.y))

    #expect(selection.selected == selected)
  }

  @Test func smallMovesCountFromWhereThePointerWasNotAddedUp() throws {
    var selection = try selection()
    let start = try middle(2)

    for step in [10.0, -10, 10, -10, 10] {
      _ = selection.move(to: CGPoint(x: start.x + step, y: start.y))
    }

    #expect(selection.selected == nil)
  }

  @Test func onceMovedTheCardUnderThePointerIsSelected() throws {
    var selection = try selection()

    let first = selection.move(to: try middle(3))
    #expect(first)
    #expect(selection.selected == 3)
    let again = selection.move(to: try middle(3))
    #expect(!again, "the same card again changes nothing")
    let back = selection.move(to: try middle(2))
    #expect(back, "small moves count once it has moved")
    #expect(selection.selected == 2)
  }

  /// Windows on top of each other fan out past their card; a click there picks the card too.
  @Test func theFanPastACardSelectsIt() throws {
    var selection = try selection()
    let card = try frame(3)

    _ = selection.move(to: CGPoint(x: card.maxX + OverviewStyle.overshoot.width - 1, y: card.midY))

    #expect(selection.selected == 3)
  }

  @Test func betweenCardsTheSelectionStays() throws {
    var selection = try selection()
    _ = selection.move(to: try middle(3))
    let card = try frame(3)
    let between = CGPoint(x: card.minX - OverviewStyle.overshoot.width - 2, y: card.midY)
    #expect(scene().card(at: between) == nil)

    let changed = selection.move(to: between)
    #expect(!changed)
    #expect(selection.selected == 3)
  }

  /// A display's current card is selected as any other: closing into it focuses its display.
  @Test(arguments: [5, 4])
  func aCardOnAnotherDisplayIsSelected(number: Int) throws {
    var selection = try selection()

    _ = selection.move(to: try middle(number))

    #expect(selection.selected == number)
  }

  @Test func afterASwitchThePointerMustMoveClearlyAgain() throws {
    var selection = try selection()
    _ = selection.move(to: try middle(3))
    let there = try middle(3)

    selection.rearm(showing: scene(current: 2))
    #expect(selection.selected == nil)
    _ = selection.move(to: CGPoint(x: there.x + 10, y: there.y))
    #expect(selection.selected == nil)
    _ = selection.move(to: CGPoint(x: there.x + 30, y: there.y))
    #expect(selection.selected == 3)
  }

  /// During a sideways swipe the pointer selects nothing, but where it went counts for the
  /// re-arm at the swipe's end.
  @Test func aReArmCountsFromWhereThePointerWasNoted() throws {
    var selection = try selection()
    _ = selection.move(to: try middle(3))
    let noted = try middle(1)

    selection.notePointer(at: noted)
    #expect(selection.selected == 3)
    selection.rearm(showing: scene())
    _ = selection.move(to: CGPoint(x: noted.x + 10, y: noted.y))

    #expect(selection.selected == nil)
  }
}
