import CoreGraphics
import Testing

@testable import ErwinCore

/// A window that is a half column of its own.
private let half: ColumnID? = nil
/// The column ID of the full windows.
private let full = ColumnID(9)
private let first = ColumnID(1)
private let second = ColumnID(2)
private let viewWidth = StripColumns.viewWidth
private let halfWidth = StripColumns.halfWidth

private func packed(_ columnIDs: [ColumnID?]) -> StripColumns {
  StripColumns(columnIDs: columnIDs, widths: [full: viewWidth])
}

@Suite("Strip layout: columns")
struct StripColumnsTests {
  @Test(
    arguments: [
      ([half, half, half], [[0], [1], [2]]),
      ([first, first, half], [[0, 1], [2]]),
      ([first, first, first, half], [[0, 1, 2], [3]]),
      ([first, half, first], [[0], [1], [2]]),
      ([first, first, second, second], [[0, 1], [2, 3]]),
      ([first, first, second, second, second, second], [[0, 1], [2, 3, 4, 5]]),
      ([], []),
    ] as [([ColumnID?], [[Int]])])
  func consecutiveWindowsWithTheSameColumnShareIt(columnIDs: [ColumnID?], columns: [[Int]]) {
    #expect(packed(columnIDs).columns == columns)
  }

  @Test func aSingleWindowWithAFullColumnIsTwoHalvesWide() {
    #expect(packed([full, first, first, half]).widths == [viewWidth, halfWidth, halfWidth])
  }

  @Test func aColumnOfSeveralWindowsTakesItsWidth() {
    #expect(packed([full, full, half]).widths == [viewWidth, halfWidth])
  }

  @Test func aColumnCanBeAnyWidth() {
    let columns = StripColumns(
      columnIDs: [first, second, half], widths: [first: 300, second: 600])
    #expect(columns.widths == [300, 600, halfWidth])
    #expect(columns.visible(from: 0) == 0..<2)
    #expect(columns.visible(from: 1) == 1..<2, "600 and 500 don't fit together")
  }

  @Test(
    arguments: [
      (([half, half, half], 0), 0..<2),
      (([half, half, half], 2), 2..<3),
      (([half, full, half], 0), 0..<1),
      (([half, full, half], 1), 1..<2),
      (([full, half], 0), 0..<1),
    ] as [(([ColumnID?], Int), Range<Int>)])
  func theViewShowsTheWholeColumnsThatFit(strip: ([ColumnID?], start: Int), visible: Range<Int>) {
    #expect(packed(strip.0).visible(from: strip.start) == visible)
  }

  @Test(arguments: [
    (0, Int?(1), 0),  // already in view
    (0, 2, 1),  // one column to the right: just far enough
    (0, 3, 2),
    (2, 0, 0),  // to the left: it becomes the leftmost
    (3, 3, 2),  // the last column alone would leave empty space after it
    (0, nil, 0),
    (9, nil, 2),  // a start past the end comes back
  ])
  func scrollingShowsTheFocusedColumnWithTheLeastMovement(
    previous: Int, focused: Int?, start: Int
  ) {
    let columns = packed([half, half, half, half])
    #expect(columns.fittedStart(previous: previous, focused: focused) == start)
  }

  @Test func aFullColumnIsShownOnItsOwn() {
    let columns = packed([half, full, half])
    #expect(columns.fittedStart(previous: 0, focused: 1) == 1)
    #expect(columns.fittedStart(previous: 0, focused: 2) == 2, "the full one can't share the view")
  }

  @Test(
    arguments: [
      ([half, half, half, half], [0, 1, 2]),
      ([half, full, half], [0, 1, 2]),
      ([half, half], [0]),
      ([full], [0]),
      ([], []),
    ] as [([ColumnID?], [Int])])
  func theViewCanStartAtEveryColumnThatLeavesNoSpaceAfterTheEnd(
    columnIDs: [ColumnID?], starts: [Int]
  ) {
    #expect(packed(columnIDs).starts == starts)
  }
}
