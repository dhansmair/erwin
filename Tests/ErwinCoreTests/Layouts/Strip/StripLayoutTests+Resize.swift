import CoreGraphics
import Testing

@testable import ErwinCore

@Suite("Strip layout: following a resize")
struct StripLayoutResizeTests {
  private let area = CGRect(x: 0, y: 0, width: 1000, height: 600)
  private let layout = StripLayout()

  private func frames(_ windows: [WindowID], _ state: StripLayoutState) -> [CGRect] {
    layout.frames(of: windows, state: state, startingAt: 0, in: area, gaps: LayoutGaps())
  }

  private func resized(
    _ index: Int, to frame: CGRect, of windows: [WindowID], _ state: StripLayoutState
  ) -> StripLayoutState? {
    layout.state(
      after: ResizedWindow(index: index, frame: frame), of: windows, state: state, in: area,
      gaps: LayoutGaps())
  }

  @Test func aDraggedSideEdgeSetsTheColumnsWidth() throws {
    let windows = windowIDs(count: 3)
    let state = try #require(
      resized(0, to: CGRect(x: 0, y: 0, width: 700, height: 600), of: windows, .init()))
    #expect(frames(windows, state).map(\.minX) == [0, 700, 1200])
    #expect(frames(windows, state).map(\.width) == [700, 500, 500])
    #expect(state.place(of: windows[0], in: windows)?.description == "70%")
  }

  @Test func theLeftEdgeSetsTheWidthToo() throws {
    let windows = windowIDs(count: 2)
    let state = try #require(
      resized(1, to: CGRect(x: 300, y: 0, width: 700, height: 600), of: windows, .init()))
    #expect(frames(windows, state)[1].width == 700)
  }

  @Test(arguments: [(CGFloat(20), 100), (1400, 1000)])
  func theWidthStaysWithinTheView(points: CGFloat, width: Int) throws {
    let windows = windowIDs(count: 2)
    let state = try #require(
      resized(0, to: CGRect(x: 0, y: 0, width: points, height: 600), of: windows, .init()))
    #expect(state.place(of: windows[0], in: windows)?.width == width)
  }

  @Test(arguments: [CGFloat(500), 501, 499])
  func aChangeOfAPointAtMostIsNoResize(width: CGFloat) {
    let windows = windowIDs(count: 2)
    #expect(
      resized(0, to: CGRect(x: 0, y: 0, width: width, height: 600), of: windows, .init()) == nil)
  }

  @Test func aStackedColumnKeepsItsWindowsTogetherAtItsNewWidth() throws {
    let windows = windowIDs(count: 3)
    let stacked = StripLayoutState(columns: [Array(windows[0..<2])])
    let state = try #require(
      resized(1, to: CGRect(x: 0, y: 300, width: 400, height: 300), of: windows, stacked))
    #expect(frames(windows, state).map(\.width) == [400, 400, 500])
    #expect(frames(windows, state)[2].minX == 400)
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
