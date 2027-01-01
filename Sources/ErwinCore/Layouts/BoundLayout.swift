import CoreGraphics

/// A layout bound to its field of `LayoutStates`, so a workspace can use the active layout
/// without knowing the type of its state. Only a scrolling layout answers the view's questions.
protocol BoundLayout {
  var scrolls: Bool { get }
  var placesWindows: Bool { get }

  /// `states` once a workspace with `windows` switched to this layout.
  func states(beginningWith windows: [WindowID], states: LayoutStates) -> LayoutStates

  func frames(
    of windows: [WindowID], states: LayoutStates, view: ViewAnchor<Int>, in area: CGRect,
    gaps: LayoutGaps
  ) -> [CGRect]

  func states(
    after resize: ResizedWindow, of windows: [WindowID], states: LayoutStates, in area: CGRect,
    gaps: LayoutGaps
  ) -> LayoutStates?

  func openingIndex(at index: Int, in windows: [WindowID], states: LayoutStates) -> Int

  func take(
    _ step: LayoutStep, with window: WindowID, in windows: inout [WindowID],
    states: inout LayoutStates
  ) -> StepOutcome?

  var takesStepsBack: Bool { get }

  func placeDescription(
    of window: WindowID, in windows: [WindowID], states: LayoutStates
  ) -> String?

  func windows(
    _ side: Side, of index: Int, in windows: [WindowID], states: LayoutStates
  ) -> WindowsBeside

  func pages(of windows: [WindowID], states: LayoutStates) -> [Range<Int>]

  func restingViews(
    of windows: [WindowID], states: LayoutStates, current: ViewAnchor<Int>, in area: CGRect,
    gaps: LayoutGaps
  ) -> [RestingView]

  func fittedView(
    of windows: [WindowID], states: LayoutStates, from view: ViewAnchor<Int>,
    showing focused: Int?
  ) -> ViewAnchor<Int>?

  func scrollTarget(
    to view: ViewAnchor<Int>, of windows: [WindowID], states: LayoutStates, used: [Int]
  ) -> ScrollTarget?

  func view(
    _ view: ViewAnchor<Int>, whenLeaving index: Int, of windows: [WindowID], states: LayoutStates
  ) -> ViewAnchor<Int>?

  func insertionIndex(
    for windowID: WindowID, at index: Int, of windows: [WindowID], states: LayoutStates
  ) -> Int
}
