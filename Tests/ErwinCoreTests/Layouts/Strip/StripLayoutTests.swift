import CoreGraphics
import Testing

@testable import ErwinCore

/// A column of the strip, for building one.
private enum Column {
  case half
  case full
  /// Half wide, holding this many windows.
  case stacked(Int)

  var count: Int {
    if case .stacked(let count) = self { return count }
    return 1
  }
}

private let half = Column.half
private let full = Column.full

@Suite("Strip layout: frames")
struct StripLayoutTests {
  private let area = CGRect(x: 0, y: 0, width: 1000, height: 600)

  /// The frames of windows 1, 2, ... filling `columns` in order.
  private func frames(
    _ columns: [Column], view: ViewAnchor<Int> = .start(0), in area: CGRect? = nil,
    gaps: LayoutGaps = LayoutGaps(), limited: [TiledWindow] = []
  ) -> [CGRect] {
    let windows = windowIDs(count: columns.map(\.count).reduce(0, +))
    var members: [[WindowID]] = []
    var full: Set<WindowID> = []
    var next = 0
    for column in columns {
      members.append(Array(windows[next..<next + column.count]))
      if case .full = column { full.insert(windows[next]) }
      next += column.count
    }
    return StripLayout().frames(
      of: windows.map { id in limited.first { $0.id == id } ?? TiledWindow(id) },
      state: StripLayoutState(columns: members, full: full),
      view: view, in: area ?? self.area, gaps: gaps)
  }

  @Test func noWindowsGiveNoFrames() {
    #expect(frames([]).isEmpty)
  }

  @Test func twoHalvesLookLikeTall() {
    // With gaps and an odd area, so the rounding has to agree too.
    let odd = CGRect(x: 55, y: 38, width: 1745, height: 1131)
    let gaps = LayoutGaps(inner: 8, outer: 12)
    #expect(
      frames([half, half], in: odd, gaps: gaps)
        == TallLayout().frames(count: 2, in: odd, gaps: gaps))
  }

  @Test func aFullWindowLooksLikeFull() {
    let gaps = LayoutGaps(inner: 8, outer: 12)
    #expect(frames([full], gaps: gaps) == FullLayout().frames(count: 1, in: area, gaps: gaps))
  }

  @Test func aColumnIsNoWiderThanItsWindowAllowsAndTheNextFollowsIt() {
    let limits = [TiledWindow(WindowID(1), maxWidth: 400)]
    #expect(
      frames([half, half], limited: limits).map(\.minX) == [0, 400]
        && frames([half, half], limited: limits)[0].width == 400)
  }

  @Test func aColumnIsAsWideAsItsWindowNeedsAndTheNextFollowsIt() {
    let limits = [TiledWindow(WindowID(1), minWidth: 600)]
    #expect(
      frames([half, half], limited: limits).map(\.minX) == [0, 600]
        && frames([half, half], limited: limits)[0].width == 600)
  }

  /// A window whose minimum is above another's maximum in the same column can't be made
  /// narrower, so its minimum sets the width.
  @Test func inAColumnTheWidestMinimumWinsOverTheNarrowestMaximum() {
    let limits = [TiledWindow(WindowID(1), maxWidth: 300), TiledWindow(WindowID(2), minWidth: 450)]
    #expect(frames([.stacked(2), half], limited: limits).map(\.width) == [450, 450, 500])
  }

  @Test func twoWindowsShareAColumnHalfHighEach() {
    #expect(
      frames([.stacked(2), half]) == [
        CGRect(x: 0, y: 0, width: 500, height: 300),
        CGRect(x: 0, y: 300, width: 500, height: 300),
        CGRect(x: 500, y: 0, width: 500, height: 600),
      ])
  }

  @Test(arguments: [3, 4])
  func theWindowsOfAColumnAreEquallyHighWithTheInnerGapBetween(count: Int) {
    let gaps = LayoutGaps(inner: 10)
    let column = frames([.stacked(count)], gaps: gaps)
    let height = (600 - 10 * (count - 1)) / count
    #expect(column.map(\.height).allSatisfy { abs($0 - CGFloat(height)) <= 1 })
    #expect(zip(column, column.dropFirst()).allSatisfy { $1.minY == $0.maxY + 10 })
    #expect(column.first?.minY == 0)
    #expect(column.last?.maxY == 600)
    #expect(column.map(\.width).allSatisfy { $0 == 495 }, "half of 1000 less the gap")
  }

  @Test func columnsLeftOfTheViewLieOffItsLeftEdge() {
    let result = frames([half, half, half, half], view: .start(2))
    #expect(result.map(\.minX) == [-1000, -500, 0, 500])
  }

  @Test func aViewAtAColumnsEndEndsItAtTheAreasRightEdge() {
    let gaps = LayoutGaps(inner: 10, outer: 20)
    let result = frames([full, half], view: .end(1), gaps: gaps)
    #expect(result[1].maxX == area.maxX - 20, "less the outer gap")
    #expect(result[0].minX < area.minX, "the full column is cut")
    #expect(result[0].maxX == result[1].minX - 10)
  }

  @Test func columnsFollowEachOtherWithoutAGap() {
    let result = frames([half, full, half])
    #expect(result.map(\.minX) == [0, 500, 1500])
    #expect(result.map(\.width) == [500, 1000, 500])
  }

  @Test func columnsOutOfViewLieWhollyOffTheAreaWithAWiderOuterGap() {
    let gaps = LayoutGaps(inner: 4, outer: 20)
    #expect(frames([half, half, half], gaps: gaps)[2].minX == area.maxX)
    #expect(frames([half, half, half], view: .start(1), gaps: gaps)[0].maxX == area.minX)
  }

  @Test func pagesIncludeTheInnerGap() {
    let result = frames(
      [half, half, half, half], in: CGRect(x: 0, y: 0, width: 1010, height: 600),
      gaps: LayoutGaps(inner: 10))
    #expect(result.map(\.minX) == [0, 510, 1020, 1530])
    #expect(result.map(\.width) == [500, 500, 500, 500])
  }

  /// An odd page, so the two halves differ by a point, and an outer gap narrower than the inner
  /// one, so no column out of view is pushed clear of the area.
  private let oddArea = CGRect(x: 55, y: 38, width: 1745, height: 1131)
  private let oddGaps = LayoutGaps(inner: 8, outer: 5)

  @Test func halvesOnEveryPageEitherSideOfTheViewLookLikeTall() {
    let tall = TallLayout().frames(count: 2, in: oddArea, gaps: oddGaps)
    let page = tall[1].maxX - tall[0].minX + oddGaps.inner
    let result = frames(
      Array(repeating: half, count: 6), view: .start(2), in: oddArea, gaps: oddGaps)
    let expected = (0..<6).map { index in
      tall[index % 2].offsetBy(dx: CGFloat(index / 2 - 1) * page, dy: 0)
    }
    #expect(result == expected)
  }

  @Test func aFullColumnInTheSecondHalfSpansAPage() {
    let tall = TallLayout().frames(count: 2, in: oddArea, gaps: oddGaps)
    let page = tall[1].maxX - tall[0].minX + oddGaps.inner
    let result = frames([half, full, half], in: oddArea, gaps: oddGaps)
    #expect(result[1].minX == tall[1].minX)
    #expect(result[1].width == tall[1].maxX - tall[0].minX)
    #expect(result[2] == tall[1].offsetBy(dx: page, dy: 0))
  }

  @Test func anyWindowOfAColumnPicksIt() {
    #expect(frames([half, .stacked(2), half], view: .start(2))[1].minX == 0)
  }
}
