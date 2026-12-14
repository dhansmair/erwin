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
    #expect(columns.visible(at: 0) == 0..<2)
    #expect(columns.visible(at: 300) == 1..<2, "600 and 500 don't fit together")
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
    let columns = packed(strip.0)
    #expect(columns.visible(at: columns.position(of: .start(strip.start))) == visible)
  }

  @Test func aColumnCutByTheViewIsntInIt() {
    let columns = widths(600, 600)
    #expect(columns.visible(at: columns.position(of: .end(1))) == 1..<2)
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
    #expect(columns.fitted(previous: .start(previous), focused: focused) == .start(start))
  }

  /// Columns that don't add up to one view: one focused on the right ends at the view's right
  /// edge, and the column before it is cut.
  @Test(
    arguments: [
      ([508, 500], ViewAnchor<Int>.start(0), 1, ViewAnchor<Int>.end(1)),
      ([600, 600], .start(0), 1, .end(1)),
      ([1000, 500], .start(0), 1, .end(1)),
      ([500, 1000, 500], .start(0), 2, .end(2)),
      ([500, 1000, 500], .start(0), 1, .start(1)),
      ([600, 600], .end(1), 0, .start(0)),
      ([600, 600, 600], .end(2), 1, .start(1)),
      ([600, 600, 600], .start(0), 1, .end(1)),
      ([600, 600, 600], .end(1), 1, .end(1)),
    ])
  func aColumnFocusedOnTheRightEndsAtTheViewsRightEdge(
    widths columnWidths: [Int], previous: ViewAnchor<Int>, focused: Int, view: ViewAnchor<Int>
  ) {
    #expect(Self.columns(columnWidths).fitted(previous: previous, focused: focused) == view)
  }

  /// Even where whole columns would fill the view exactly, the view scrolls only as far as the
  /// focused column needs.
  @Test(
    arguments: [
      ([450, 550, 500], ViewAnchor<Int>.end(2), 1, ViewAnchor<Int>.start(1)),
      ([1000, 500, 500], .start(0), 1, .end(1)),
      ([500, 500, 1000], .start(2), 1, .start(1)),
      ([300, 700, 600, 400], .start(0), 2, .end(2)),
      ([1000, 500, 500, 1000], .start(3), 2, .start(2)),
    ])
  func wholeColumnsThatWouldFillTheViewDontPullItFurther(
    widths columnWidths: [Int], previous: ViewAnchor<Int>, focused: Int, view: ViewAnchor<Int>
  ) {
    #expect(Self.columns(columnWidths).fitted(previous: previous, focused: focused) == view)
  }

  @Test(
    arguments: [
      ([500, 500, 500], ViewAnchor<Int>.end(0), ViewAnchor<Int>.start(0)),
      ([600, 600], .start(1), .end(1)),
      ([600, 600, 600], .start(2), .end(2)),
      ([500, 500, 500], .end(2), .start(1)),
      ([300, 300], .end(1), .start(0)),
      ([600, 600, 600], .end(1), .end(1)),
      ([600, 600], .start(9), .end(1)),
    ])
  func theViewStaysWithinTheStripsEnds(
    widths columnWidths: [Int], view: ViewAnchor<Int>, clamped: ViewAnchor<Int>
  ) {
    #expect(Self.columns(columnWidths).clamped(view) == clamped)
  }

  @Test(
    arguments: [
      ([half, half, half, half], [ViewAnchor<Int>.start(0), .start(1), .start(2)]),
      ([half, full, half], [.start(0), .start(1), .end(2)]),
      ([half, half], [.start(0)]),
      ([full], [.start(0)]),
      ([], []),
    ] as [([ColumnID?], [ViewAnchor<Int>])])
  func theViewCanRestAtEveryColumnsStartWithinTheStripsEnds(
    columnIDs: [ColumnID?], views: [ViewAnchor<Int>]
  ) {
    #expect(packed(columnIDs).restingViews(current: .start(0)) == views)
  }

  @Test func aViewAtAColumnsEndRestsBetweenTheStarts() {
    #expect(
      widths(600, 600, 600).restingViews(current: .end(1)) == [
        .start(0), .end(1), .start(1), .end(2),
      ])
  }
}

private func widths(_ widths: Int...) -> StripColumns {
  StripColumnsTests.columns(widths)
}

extension StripColumnsTests {
  /// One window per column, `widths` wide.
  fileprivate static func columns(_ widths: [Int]) -> StripColumns {
    let ids = widths.indices.map { ColumnID($0 + 1) }
    return StripColumns(
      columnIDs: ids, widths: Dictionary(uniqueKeysWithValues: zip(ids, widths)))
  }
}
