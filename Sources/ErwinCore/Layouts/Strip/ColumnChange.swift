/// What `StripLayoutState.shrink` or `grow` did to the focused window's column.
package enum ColumnChange: Equatable, Sendable {
  case changed
  /// `grow` on a window that is already a full column, or as wide as its column's windows allow.
  case alreadyFull
  /// `shrink` in the last column: there is no next window to pull in.
  case nothingToPullIn
  /// `shrink` on a column holding `StripLayoutState.maxPerColumn` windows.
  case columnFull
  /// The window isn't in the list.
  case notInList
}
