import CoreGraphics

/// A layout wider than its area, seen through a view that scrolls. A view is anchored at the
/// index of a window.
package protocol ScrollingLayout: Layout {
  func frames(
    of windows: [TiledWindow], state: State, view: ViewAnchor<Int>, in area: CGRect,
    gaps: LayoutGaps
  ) -> [CGRect]

  /// Left to right: where a swipe can settle, the `current` view among them.
  func restingViews(
    of windows: [TiledWindow], state: State, current: ViewAnchor<Int>, in area: CGRect,
    gaps: LayoutGaps
  ) -> [RestingView]

  /// `view` moved the least that shows window `focused` whole.
  func fittedView(
    of windows: [TiledWindow], state: State, from view: ViewAnchor<Int>, showing focused: Int?
  ) -> ViewAnchor<Int>

  /// `view`, or the nearest the layout's ends allow, and where focus goes if the focused window
  /// isn't in view. `used` are the windows that had the focus, the focused one first. `nil` if
  /// there is no such view.
  func scrollTarget(
    to view: ViewAnchor<Int>, of windows: [TiledWindow], state: State, used: [Int]
  ) -> ScrollTarget?

  /// `view` once the window at `index` leaves the list, by its index in the list before: the
  /// edge the view is anchored at stays where it is. `nil` if no window is left.
  func view(
    _ view: ViewAnchor<Int>, whenLeaving index: Int, of windows: [TiledWindow], state: State
  ) -> ViewAnchor<Int>?

  /// Where `windowID`, joining the list at `index`, goes instead.
  func insertionIndex(
    for windowID: WindowID, at index: Int, of windows: [TiledWindow], state: State
  ) -> Int
}

extension ScrollingLayout {
  package func insertionIndex(
    for windowID: WindowID, at index: Int, of windows: [TiledWindow], state: State
  ) -> Int {
    index
  }

  package func frames(
    of windows: [TiledWindow], state: State, in area: CGRect, gaps: LayoutGaps
  ) -> [CGRect] {
    frames(of: windows, state: state, view: .start(0), in: area, gaps: gaps)
  }
}
