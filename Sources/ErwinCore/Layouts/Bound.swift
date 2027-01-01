import CoreGraphics

struct Bound<L: Layout>: BoundLayout {
  let layout: L
  let state: WritableKeyPath<LayoutStates, L.State>

  var scrolls: Bool { false }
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
      of: states.tiledWindows(windows), state: states[keyPath: state], in: area, gaps: gaps)
  }

  func states(
    after resize: ResizedWindow, of windows: [WindowID], states: LayoutStates, in area: CGRect,
    gaps: LayoutGaps
  ) -> LayoutStates? {
    layout.state(
      after: resize, of: states.tiledWindows(windows), state: states[keyPath: state],
      in: area, gaps: gaps
    ).map { updated in
      var states = states
      states[keyPath: state] = updated
      return states
    }
  }

  func openingIndex(at index: Int, in windows: [WindowID], states: LayoutStates) -> Int {
    layout.openingIndex(at: index, in: windows, state: states[keyPath: state])
  }

  var takesStepsBack: Bool { L.takesStepsBack }

  func take(
    _ step: LayoutStep, with window: WindowID, in windows: inout [WindowID],
    states: inout LayoutStates
  ) -> StepOutcome? {
    var tiled = states.tiledWindows(windows)
    let outcome = layout.take(step, with: window, in: &tiled, state: &states[keyPath: state])
    windows = tiled.map(\.id)
    return outcome
  }

  func placeDescription(
    of window: WindowID, in windows: [WindowID], states: LayoutStates
  ) -> String? {
    layout.placeDescription(
      of: window, in: states.tiledWindows(windows), state: states[keyPath: state])
  }

  func windows(
    _ side: Side, of index: Int, in windows: [WindowID], states: LayoutStates
  ) -> WindowsBeside {
    layout.windows(side, of: index, in: windows, state: states[keyPath: state])
  }

  func pages(of windows: [WindowID], states: LayoutStates) -> [Range<Int>] {
    layout.pages(of: windows, state: states[keyPath: state])
  }

  func restingViews(
    of windows: [WindowID], states: LayoutStates, current: ViewAnchor<Int>, in area: CGRect,
    gaps: LayoutGaps
  ) -> [RestingView] {
    []
  }

  func fittedView(
    of windows: [WindowID], states: LayoutStates, from view: ViewAnchor<Int>,
    showing focused: Int?
  ) -> ViewAnchor<Int>? {
    nil
  }

  func scrollTarget(
    to view: ViewAnchor<Int>, of windows: [WindowID], states: LayoutStates, used: [Int]
  ) -> ScrollTarget? {
    nil
  }

  func view(
    _ view: ViewAnchor<Int>, whenLeaving index: Int, of windows: [WindowID], states: LayoutStates
  ) -> ViewAnchor<Int>? {
    guard view.window == index else { return view }
    let successor = index + 1 < windows.count ? index + 1 : index - 1
    return successor >= 0 ? view.map { _ in successor } : nil
  }

  func insertionIndex(
    for windowID: WindowID, at index: Int, of windows: [WindowID], states: LayoutStates
  ) -> Int {
    index
  }
}
