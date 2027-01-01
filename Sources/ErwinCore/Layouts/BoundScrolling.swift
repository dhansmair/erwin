import CoreGraphics

struct BoundScrolling<L: ScrollingLayout>: BoundLayout {
  let layout: L
  let state: WritableKeyPath<LayoutStates, L.State>

  var scrolls: Bool { true }
  var placesWindows: Bool { L.placesWindows }

  func states(beginningWith windows: [WindowID], states: LayoutStates) -> LayoutStates {
    var states = states
    states[keyPath: state].begin(with: windows)
    return states
  }

  func frames(
    of windows: [WindowID], states: LayoutStates, view: ViewAnchor<Int>, in area: CGRect,
    gaps: LayoutGaps
  ) -> [CGRect] {
    layout.frames(
      of: states.tiledWindows(windows), state: states[keyPath: state], view: view, in: area,
      gaps: gaps)
  }

  func states(
    after resize: ResizedWindow, of windows: [WindowID], states: LayoutStates, in area: CGRect,
    gaps: LayoutGaps
  ) -> LayoutStates? {
    Bound(layout: layout, state: state).states(
      after: resize, of: windows, states: states, in: area, gaps: gaps)
  }

  func openingIndex(at index: Int, in windows: [WindowID], states: LayoutStates) -> Int {
    layout.openingIndex(at: index, in: windows, state: states[keyPath: state])
  }

  func restingViews(
    of windows: [WindowID], states: LayoutStates, current: ViewAnchor<Int>, in area: CGRect,
    gaps: LayoutGaps
  ) -> [RestingView] {
    layout.restingViews(
      of: states.tiledWindows(windows), state: states[keyPath: state], current: current,
      in: area, gaps: gaps)
  }

  func fittedView(
    of windows: [WindowID], states: LayoutStates, from view: ViewAnchor<Int>,
    showing focused: Int?
  ) -> ViewAnchor<Int>? {
    layout.fittedView(
      of: states.tiledWindows(windows), state: states[keyPath: state], from: view,
      showing: focused)
  }

  func scrollTarget(
    to view: ViewAnchor<Int>, of windows: [WindowID], states: LayoutStates, focused: Int?
  ) -> ScrollTarget? {
    layout.scrollTarget(
      to: view, of: states.tiledWindows(windows), state: states[keyPath: state],
      focused: focused)
  }

  func view(
    _ view: ViewAnchor<Int>, whenLeaving index: Int, of windows: [WindowID], states: LayoutStates
  ) -> ViewAnchor<Int>? {
    layout.view(
      view, whenLeaving: index, of: states.tiledWindows(windows),
      state: states[keyPath: state])
  }

  func insertionIndex(
    for windowID: WindowID, at index: Int, of windows: [WindowID], states: LayoutStates
  ) -> Int {
    layout.insertionIndex(
      for: windowID, at: index, of: states.tiledWindows(windows),
      state: states[keyPath: state])
  }
}
