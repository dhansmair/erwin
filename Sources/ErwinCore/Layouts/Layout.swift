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
}

extension Layout {
  package static var placesWindows: Bool { true }

  package func openingIndex(at index: Int, in windows: [WindowID], state: State) -> Int { index }

  package func state(
    after resize: ResizedWindow, of windows: [TiledWindow], state: State, in area: CGRect,
    gaps: LayoutGaps
  ) -> State? {
    nil
  }
}
