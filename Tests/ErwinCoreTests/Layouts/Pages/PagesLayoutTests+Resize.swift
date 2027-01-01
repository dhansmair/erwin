import CoreGraphics
import Testing

@testable import ErwinCore

/// Dragging the dividers of a page: windows 1 and 2 stacked beside 3 and 4, and window 5 on the
/// next page.
@Suite("Pages layout: resizing")
struct PagesLayoutResizeTests {
  private static let area = CGRect(x: 0, y: 0, width: 1000, height: 600)
  private let layout = PagesLayout()

  /// The frames after window `index` is dragged to `frame`, with the page of window `view` shown,
  /// or `nil` when nothing follows.
  private func frames(
    dragging index: Int, to frame: CGRect, view: Int = 0, windows count: Int = 5
  ) -> [CGRect]? {
    let windows = windowIDs(count: count).map { TiledWindow($0) }
    let resize = ResizedWindow(index: index, frame: frame, view: .start(view))
    return layout.state(
      after: resize, of: windows, state: PagesLayoutState(), in: Self.area, gaps: LayoutGaps()
    ).map {
      layout.frames(
        of: windows, state: $0, view: .start(view), in: Self.area, gaps: LayoutGaps())
    }
  }

  @Test func theDividerBetweenTheColumnsMovesEveryWindowOfThePage() throws {
    let frames = try #require(
      frames(dragging: 0, to: CGRect(x: 0, y: 0, width: 700, height: 300)))
    #expect(frames[..<4].map(\.width) == [700, 700, 300, 300])
    #expect(frames[..<4].map(\.maxX) == [700, 700, 1000, 1000])
    #expect(frames[4].width == 1000, "the next page keeps its sizes")
  }

  @Test func theDividerBetweenTwoRowsMovesOnlyThose() throws {
    let frames = try #require(
      frames(dragging: 3, to: CGRect(x: 500, y: 200, width: 500, height: 400)))
    #expect(frames[..<4].map(\.height) == [300, 300, 200, 400])
  }

  @Test(arguments: [
    (0, CGRect(x: 100, y: 0, width: 400, height: 300)),
    (2, CGRect(x: 500, y: 0, width: 400, height: 300)),
    (1, CGRect(x: 0, y: 300, width: 500, height: 200)),
  ])
  func theOuterEdgesOfThePageAreNoDividers(index: Int, frame: CGRect) {
    #expect(frames(dragging: index, to: frame) == nil)
  }

  @Test func aWindowAloneOnItsPageHasNoDivider() {
    #expect(frames(dragging: 4, to: CGRect(x: 0, y: 0, width: 800, height: 600), view: 4) == nil)
  }

  @Test func aDividerStopsATenthFromEitherSide() throws {
    let frames = try #require(
      frames(dragging: 0, to: CGRect(x: 0, y: 0, width: 990, height: 300)))
    #expect(frames[0].width == 900)
  }

  /// Window 2 can't be narrower than 700 points, so it shows 200 points over window 1. Dragged
  /// wider, its edge is the divider, however many steps the drag reports.
  @Test(arguments: [(250, 250), (310, 500)])
  func aWindowWiderThanItsColumnMovesTheDividerOnlyWhenDraggedWider(
    edge: CGFloat, divider: CGFloat
  ) {
    let windows = [TiledWindow(WindowID(1)), TiledWindow(WindowID(2), minWidth: 700)]
    let frame = CGRect(x: edge, y: 0, width: 1000 - edge, height: 600)
    var state = PagesLayoutState()
    for _ in 1...5 {
      let resize = ResizedWindow(index: 1, frame: frame, view: .start(0))
      state =
        layout.state(after: resize, of: windows, state: state, in: Self.area, gaps: LayoutGaps())
        ?? state
    }
    let frames = layout.frames(
      of: windows, state: state, view: .start(0), in: Self.area, gaps: LayoutGaps())
    #expect(frames[0].width == divider)
  }

  @Test func onALaterPageTheDividerMovesThereOnly() throws {
    let frames = try #require(
      frames(
        dragging: 4, to: CGRect(x: 0, y: 0, width: 300, height: 600), view: 4, windows: 6))
    #expect(frames[4...].map(\.width) == [300, 700])
    #expect(frames[..<4].allSatisfy { $0.width == 500 })
  }
}
