import CoreGraphics

/// The view of a scrolling layout.
extension Workspace {
  package var scrolls: Bool { layout.bound.scrolls }

  /// One place the view can rest, where a swipe can settle.
  package struct View: Equatable, Sendable {
    /// How far the view is scrolled from the first one, in points.
    package let offset: CGFloat
    package let anchor: ViewAnchor<WindowID>
    package let isCurrent: Bool
    package let arrangement: [Placement]
  }

  /// None in a layout that doesn't scroll.
  package func views(in area: CGRect, gaps: LayoutGaps) -> [View] {
    let bound = layout.bound
    return bound.restingViews(
      of: windows, states: layoutStates, current: viewAnchor, in: area, gaps: gaps
    ).map { resting in
      let frames = bound.frames(
        of: windows, states: layoutStates, view: resting.view, in: area, gaps: gaps)
      return View(
        offset: resting.offset, anchor: resting.view.map { windows[$0] },
        isCurrent: resting.isCurrent,
        arrangement: zip(windows, frames).map { Placement(id: $0, frame: $1) })
    }
  }

  /// Scrolls to `anchor`, or as near as the layout's ends allow. If the focused window scrolled
  /// out of view, focus moves to the window in view the layout names. Returns whether focus moved.
  @discardableResult
  package mutating func scroll(to anchor: ViewAnchor<WindowID>) -> Bool {
    guard let indexed = anchor.flatMap({ windows.firstIndex(of: $0) }),
      let target = layout.bound.scrollTarget(
        to: indexed, of: windows, states: layoutStates, used: used.compactMap(windows.firstIndex))
    else { return false }
    view = target.view.map { windows[$0] }
    guard let newFocus = target.focused, newFocus != focusedIndex else { return false }
    passFocus(to: windows[newFocus])
    return true
  }

  /// The view once the window in slot `index` leaves it, as the layout keeps it; asked while
  /// the window is still in the list.
  func view(whenLeaving index: Int) -> ViewAnchor<WindowID>? {
    guard let view, let anchor = view.flatMap(windows.firstIndex(of:)) else { return view }
    return layout.bound.view(anchor, whenLeaving: index, of: windows, states: layoutStates)
      .map { $0.map { windows[$0] } }
  }

  /// Moves the view the least that shows the focused window whole. A layout that doesn't scroll
  /// leaves the view alone, so a scrolling layout finds it where it left it.
  mutating func refitView() {
    guard !windows.isEmpty else {
      view = nil
      return
    }
    guard
      let fitted = layout.bound.fittedView(
        of: windows, states: layoutStates, from: viewAnchor, showing: focusedIndex)
    else { return }
    view = fitted.map { windows[$0] }
  }
}
