import CoreGraphics
import Testing

@testable import ErwinCore

@Suite("Pages layout")
struct PagesLayoutTests {
  private static let area = CGRect(x: 0, y: 0, width: 1000, height: 600)
  private let layout = PagesLayout()

  private func frames(
    _ count: Int, showing window: Int = 0, limits: [Int: Int] = [:],
    gaps: LayoutGaps = LayoutGaps()
  ) -> [CGRect] {
    let windows = windowIDs(count: count).enumerated().map { index, id in
      TiledWindow(id, minWidth: limits[index])
    }
    return layout.frames(
      of: windows, state: PagesLayoutState(), view: .start(window), in: Self.area, gaps: gaps)
  }

  @Test func aPageIsFilledByItsColumnsAndRows() {
    #expect(
      frames(3) == [
        CGRect(x: 0, y: 0, width: 500, height: 600), CGRect(x: 500, y: 0, width: 500, height: 300),
        CGRect(x: 500, y: 300, width: 500, height: 300),
      ])
  }

  @Test func theNextPageLiesAViewFurther() {
    #expect(frames(5)[4] == CGRect(x: 1000, y: 0, width: 1000, height: 600))
    #expect(frames(5, showing: 4)[4] == Self.area)
    #expect(frames(5, showing: 4)[0].minX == -1000)
  }

  @Test(arguments: [LayoutGaps(inner: 10), LayoutGaps(outer: 20), LayoutGaps(inner: 8, outer: 12)])
  func withGapsThePagesBesideTheOneInViewLieOffTheArea(gaps: LayoutGaps) {
    for shown in [0, 4, 8] {
      for (index, frame) in frames(9, showing: shown, gaps: gaps).enumerated() {
        #expect(frame.intersects(Self.area) == (index / 4 == shown / 4), "window \(index)")
      }
    }
  }

  // MARK: - Windows that refuse a width

  @Test func aWindowTooWideForItsColumnStaysOnThePageAndCoversItsNeighbour() {
    let frames = frames(2, limits: [1: 700])
    #expect(frames[1] == CGRect(x: 300, y: 0, width: 700, height: 600))
    #expect(frames[0] == CGRect(x: 0, y: 0, width: 500, height: 600), "nothing else moves")
  }

  @Test func onTheLeftItReachesOverTheColumnBeside() {
    #expect(frames(2, limits: [0: 700])[0] == CGRect(x: 0, y: 0, width: 700, height: 600))
  }

  @Test func aWindowWiderThanThePageIsAsWideAsThePage() {
    #expect(frames(2, limits: [1: 1400])[1] == Self.area)
  }

  // MARK: - The view

  private func tiled(_ count: Int) -> [TiledWindow] {
    windowIDs(count: count).map { TiledWindow($0) }
  }

  @Test func theViewRestsOnEachPage() {
    let views = layout.restingViews(
      of: tiled(9), state: PagesLayoutState(), current: .start(5), in: Self.area,
      gaps: LayoutGaps())
    #expect(views.map(\.view) == [.start(0), .start(4), .start(8)])
    #expect(views.map(\.offset) == [0, 1000, 2000])
    #expect(views.map(\.isCurrent) == [false, true, false])
  }

  @Test(arguments: [(Int?.none, 5, 4), (Int?(2), 5, 0), (Int?(8), 0, 8)])
  func theViewFitsThePageOfTheFocusedWindow(focused: Int?, from: Int, target: Int) {
    #expect(
      layout.fittedView(
        of: tiled(9), state: PagesLayoutState(), from: .end(from), showing: focused)
        == .start(target))
  }

  @Test(arguments: [([5, 1], 5), ([1, 8, 6, 5], 6), ([1, 8], 4)])
  func aTurnedPageTakesTheFocusToTheWindowLastUsedThere(used: [Int], target: Int) {
    #expect(
      layout.scrollTarget(to: .start(6), of: tiled(9), state: PagesLayoutState(), used: used)
        == ScrollTarget(view: .start(4), focused: target))
  }

  @Test(arguments: [(4, 5, 4), (4, 4, 5), (8, 8, 7)])
  func theViewStaysOnAPageAsLongAsItHasAWindow(view: Int, leaving: Int, target: Int) {
    #expect(
      layout.view(.start(view), whenLeaving: leaving, of: tiled(9), state: PagesLayoutState())
        == .start(target))
  }

  @Test func noViewIsLeftOnceTheLastWindowLeaves() {
    #expect(
      layout.view(.start(0), whenLeaving: 0, of: tiled(1), state: PagesLayoutState()) == nil)
  }
}
