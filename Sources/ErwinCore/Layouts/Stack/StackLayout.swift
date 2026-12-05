import CoreGraphics

/// Every window in one stack: side by side, left to right (`hstack`), or above each other, top
/// to bottom (`vstack`), equally sized unless the weights say otherwise.
package struct StackLayout: Layout {
  package enum Axis: Sendable {
    case horizontal
    case vertical
  }

  let axis: Axis

  package init(axis: Axis) {
    self.axis = axis
  }

  package func frames(
    of windows: [WindowID], state: StackLayoutState, in area: CGRect, gaps: LayoutGaps
  ) -> [CGRect] {
    columns(count: windows.count, state: state).frames(in: area, gaps: gaps)
  }

  /// Follows the dividers between the windows, along the stack's axis.
  package func state(
    after resize: ResizedWindow, of windows: [WindowID], state: StackLayoutState, in area: CGRect,
    gaps: LayoutGaps
  ) -> StackLayoutState? {
    guard
      let weights = columns(count: windows.count, state: state).resize(
        index: resize.index, to: resize.frame, in: area, gaps: gaps),
      weights != state.weights
    else { return nil }
    return StackLayoutState(weights: weights)
  }

  func columns(count: Int, state: StackLayoutState) -> ColumnLayout {
    let rowCounts =
      switch axis {
      case .horizontal: Array(repeating: 1, count: count)
      case .vertical: [count]
      }
    return ColumnLayout(rowCounts: rowCounts, weights: state.weights)
  }
}
