import CoreGraphics

/// Turns a workspace's windows into one frame each, in list order, or into none for a layout that
/// places no windows (`float`). Adding a layout means a
/// conforming type with its `State`, a field for it in `LayoutStates`, and a `LayoutKind` case;
/// the compiler then asks for the case's `bound` and `symbol`.
package protocol Layout: Sendable {
  associatedtype State: LayoutState

  /// `false` for a layout that gives no frames: its windows float instead.
  static var placesWindows: Bool { get }

  func frames(
    of windows: [TiledWindow], state: State, in area: CGRect, gaps: LayoutGaps
  ) -> [CGRect]

  /// The state that puts the resized window's edges where the user dragged them, or `nil` if the
  /// layout doesn't follow: no edge it can move was moved. The other edges snap back.
  func state(
    after resize: ResizedWindow, of windows: [TiledWindow], state: State, in area: CGRect,
    gaps: LayoutGaps
  ) -> State?

  /// Where a window that opens goes in the list `windows`, when `index` is right after
  /// the focused one.
  func openingIndex(at index: Int, in windows: [WindowID], state: State) -> Int

  /// Takes the step with `window` if the layout has a meaning of its own for it, else returns
  /// `nil`. `windows` comes back in its new order.
  func take(
    _ step: LayoutStep, with window: WindowID, in windows: inout [TiledWindow],
    state: inout State
  ) -> StepOutcome?

  /// Whether the opposite of the last steps takes them back.
  static var takesStepsBack: Bool { get }

  /// The places in the list that are in view together, page by page.
  func pages(of windows: [WindowID], state: State) -> [Range<Int>]

  /// Where `window` is among its neighbours, for the answer to a step.
  func placeDescription(of window: WindowID, in windows: [TiledWindow], state: State) -> String?

  func windows(
    _ side: Side, of index: Int, in windows: [WindowID], state: State
  ) -> WindowsBeside
}

extension Layout {
  package static var placesWindows: Bool { true }

  package func openingIndex(at index: Int, in windows: [WindowID], state: State) -> Int { index }

  package func take(
    _ step: LayoutStep, with window: WindowID, in windows: inout [TiledWindow],
    state: inout State
  ) -> StepOutcome? {
    nil
  }

  package static var takesStepsBack: Bool { false }

  package func pages(of windows: [WindowID], state: State) -> [Range<Int>] { [windows.indices] }

  package func placeDescription(
    of window: WindowID, in windows: [TiledWindow], state: State
  ) -> String? {
    nil
  }

  package func windows(
    _ side: Side, of index: Int, in windows: [WindowID], state: State
  ) -> WindowsBeside {
    .asFramesLie
  }

  package func state(
    after resize: ResizedWindow, of windows: [TiledWindow], state: State, in area: CGRect,
    gaps: LayoutGaps
  ) -> State? {
    nil
  }
}
