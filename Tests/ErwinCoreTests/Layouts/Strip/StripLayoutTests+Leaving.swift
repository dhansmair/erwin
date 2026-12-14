import Testing

@testable import ErwinCore

/// Windows 1 to 4 as columns of their own, but for the column of `stacked`.
@Suite("Strip layout: the view when a window leaves")
struct StripLayoutLeavingTests {
  private func view(
    _ view: ViewAnchor<Int>, whenLeaving index: Int, stacked: [Int] = []
  ) -> ViewAnchor<Int>? {
    let windows = windowIDs(count: 4)
    let state = StripLayoutState(columns: stacked.isEmpty ? [] : [stacked.map { windows[$0] }])
    return StripLayout().view(
      view, whenLeaving: index, of: windows.map { TiledWindow($0) }, state: state)
  }

  /// The edge the view is anchored at stays where it is: a view ending at a column that goes
  /// ends at the column before it, one starting at it starts at the column after it.
  @Test(arguments: [
    (ViewAnchor<Int>.end(2), 2, ViewAnchor<Int>?.some(.end(1))),
    (.start(1), 1, .start(2)),
    (.end(0), 0, .start(1)),
    (.start(3), 3, .start(2)),
    (.end(2), 1, .end(2)),
  ])
  func theAnchoredEdgeStays(
    view anchor: ViewAnchor<Int>, leaving index: Int, view expected: ViewAnchor<Int>?
  ) {
    #expect(view(anchor, whenLeaving: index) == expected)
  }

  @Test(arguments: [ViewAnchor<Int>.end(1), .start(1)])
  func aColumnThatStaysKeepsTheView(anchor: ViewAnchor<Int>) {
    #expect(view(anchor, whenLeaving: 1, stacked: [1, 2]) == anchor.map { _ in 2 })
  }
}
