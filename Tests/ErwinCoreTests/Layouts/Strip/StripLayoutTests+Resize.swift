import CoreGraphics
import Testing

@testable import ErwinCore

@Suite("Strip layout: following a resize")
struct StripLayoutResizeTests {
  private let area = CGRect(x: 0, y: 0, width: 1000, height: 600)
  private let layout = StripLayout()

  private func frames(_ windows: [WindowID], _ state: StripLayoutState) -> [CGRect] {
    layout.frames(
      of: windows.map { TiledWindow($0) }, state: state, view: .start(0), in: area,
      gaps: LayoutGaps())
  }

  private func resized(
    _ index: Int, to frame: CGRect, of windows: [WindowID], _ state: StripLayoutState
  ) -> StripLayoutState? {
    layout.state(
      after: ResizedWindow(index: index, frame: frame, view: .start(0)),
      of: windows.map { TiledWindow($0) }, state: state,
      in: area,
      gaps: LayoutGaps())
  }

  /// Windows 1 and 2, half columns, with the width limits given.
  private func dragged(
    toWidth width: CGFloat, first: TiledWindow, second: TiledWindow
  ) throws -> [CGRect] {
    let windows = [first, second]
    let state = try #require(
      layout.state(
        after: ResizedWindow(
          index: 0, frame: CGRect(x: 0, y: 0, width: width, height: 600), view: .start(0)),
        of: windows, state: .init(), in: area, gaps: LayoutGaps()))
    return layout.frames(
      of: windows, state: state, view: .start(0), in: area, gaps: LayoutGaps())
  }

  /// The divider stops where a window's minimum width stops its column, and the column beside it
  /// gets only what that one gave up: the two still fill what they filled.
  @Test func theDividerStopsAtAWindowsMinWidth() throws {
    let frames = try dragged(
      toWidth: 300, first: TiledWindow(WindowID(1), minWidth: 450),
      second: TiledWindow(WindowID(2)))
    #expect(frames.map(\.width) == [450, 550])
    #expect(frames[1].maxX == area.maxX)
  }

  @Test func theDividerStopsAtTheNeighboursMaxWidth() throws {
    let frames = try dragged(
      toWidth: 300, first: TiledWindow(WindowID(1)),
      second: TiledWindow(WindowID(2), maxWidth: 600))
    #expect(frames.map(\.width) == [400, 600])
    #expect(frames[1].maxX == area.maxX)
  }

  @Test func theDividerBetweenTwoColumnsInViewTradesWidth() throws {
    let windows = windowIDs(count: 3)
    let state = try #require(
      resized(0, to: CGRect(x: 0, y: 0, width: 700, height: 600), of: windows, .init()))
    #expect(frames(windows, state).map(\.minX) == [0, 700, 1000])
    #expect(frames(windows, state).map(\.width) == [700, 300, 500])
    #expect(state.place(of: windows[0], in: windows)?.description == "70%")
  }

  @Test func theLeftEdgeOfTheSecondColumnIsTheSameDivider() throws {
    let windows = windowIDs(count: 2)
    let state = try #require(
      resized(1, to: CGRect(x: 300, y: 0, width: 700, height: 600), of: windows, .init()))
    #expect(frames(windows, state).map(\.width) == [300, 700])
  }

  /// The first column's left edge, and the right edge of the last column in view, which a parked
  /// one follows, are outer edges: they change their column alone.
  @Test(arguments: [
    (0, CGRect(x: 100, y: 0, width: 400, height: 600), [400, 500, 500]),
    (1, CGRect(x: 500, y: 0, width: 300, height: 600), [500, 300, 500]),
    (1, CGRect(x: 500, y: 0, width: 700, height: 600), [500, 700, 500]),
  ])
  func anOuterEdgeChangesOneColumn(index: Int, frame: CGRect, widths: [Int]) throws {
    let windows = windowIDs(count: 3)
    let state = try #require(resized(index, to: frame, of: windows, .init()))
    #expect(state.widths(of: windows) == widths)
  }

  @Test func theDividerNextToAColumnOutOfViewChangesOneColumn() throws {
    let windows = windowIDs(count: 3)
    let wide = StripLayoutState(columns: [], full: [windows[1]])
    let state = try #require(
      layout.state(
        after: ResizedWindow(
          index: 1, frame: CGRect(x: 200, y: 0, width: 800, height: 600), view: .start(1)),
        of: windows.map { TiledWindow($0) }, state: wide, in: area, gaps: LayoutGaps()))
    #expect(state.widths(of: windows) == [500, 800, 500])
  }

  @Test(arguments: [(CGFloat(20), [100, 900]), (CGFloat(1400), [900, 100])])
  func theTradeStopsAtATenth(points: CGFloat, widths: [Int]) throws {
    let windows = windowIDs(count: 2)
    let state = try #require(
      resized(0, to: CGRect(x: 0, y: 0, width: points, height: 600), of: windows, .init()))
    #expect(state.widths(of: windows) == widths)
  }

  @Test(arguments: [(CGFloat(20), 100), (1400, 1000)])
  func aLoneColumnStaysWithinTheView(points: CGFloat, width: Int) throws {
    let windows = windowIDs(count: 1)
    let state = try #require(
      resized(0, to: CGRect(x: 0, y: 0, width: points, height: 600), of: windows, .init()))
    #expect(state.widths(of: windows) == [width])
  }

  @Test(arguments: [CGFloat(500), 501, 499])
  func aChangeOfAPointAtMostIsNoResize(width: CGFloat) {
    let windows = windowIDs(count: 2)
    #expect(
      resized(0, to: CGRect(x: 0, y: 0, width: width, height: 600), of: windows, .init()) == nil)
  }

  @Test func aStackedColumnTradesWidthAsAWhole() throws {
    let windows = windowIDs(count: 3)
    let stacked = StripLayoutState(columns: [Array(windows[0..<2])])
    let state = try #require(
      resized(1, to: CGRect(x: 0, y: 300, width: 400, height: 300), of: windows, stacked))
    #expect(frames(windows, state).map(\.width) == [400, 400, 600])
    #expect(frames(windows, state)[2].minX == 400)
  }

  @Test func aColumnTradesWithAStackedOneAsAWhole() throws {
    let windows = windowIDs(count: 3)
    let stacked = StripLayoutState(columns: [Array(windows[1..<3])])
    let state = try #require(
      resized(0, to: CGRect(x: 0, y: 0, width: 600, height: 600), of: windows, stacked))
    #expect(frames(windows, state).map(\.width) == [600, 400, 400])
  }

  @Test func aFullColumnNarrows() throws {
    let windows = windowIDs(count: 2)
    let full = StripLayoutState(columns: [], full: [windows[0]])
    let state = try #require(
      resized(0, to: CGRect(x: 0, y: 0, width: 600, height: 600), of: windows, full))
    #expect(frames(windows, state).map(\.width) == [600, 500])
  }

  @Test func theDividerBetweenTwoWindowsOfAColumnMoves() throws {
    let windows = windowIDs(count: 2)
    let stacked = StripLayoutState(columns: [windows])
    let state = try #require(
      resized(0, to: CGRect(x: 0, y: 0, width: 500, height: 200), of: windows, stacked))
    #expect(frames(windows, state).map(\.height) == [200, 400])
    #expect(frames(windows, state)[1].minY == 200)
  }

  @Test func theMiddleWindowsTopEdgeMovesTheDividerAboveIt() throws {
    let windows = windowIDs(count: 3)
    let stacked = StripLayoutState(columns: [windows])
    let state = try #require(
      resized(1, to: CGRect(x: 0, y: 100, width: 500, height: 300), of: windows, stacked))
    #expect(frames(windows, state).map(\.height) == [100, 300, 200])
  }

  @Test func aLoneWindowHasNoDividerToMove() {
    let windows = windowIDs(count: 2)
    #expect(
      resized(0, to: CGRect(x: 0, y: 0, width: 500, height: 400), of: windows, .init()) == nil)
  }
}
