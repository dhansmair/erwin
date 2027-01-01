/// What a layout made of a `LayoutStep`.
package enum StepOutcome: Equatable, Sendable {
  case changed
  /// `grow` on a window that already fills the view, or is as wide as it gets.
  case alreadyFull
  /// `shrink` with no window after the column to bring into it.
  case nothingToPullIn
  /// `shrink` on a strip column holding `StripLayoutState.maxPerColumn` windows.
  case columnFull
  /// There is no window on that side, and no page to make.
  case atTheEnd
  /// The window isn't in the list.
  case notInList
}
