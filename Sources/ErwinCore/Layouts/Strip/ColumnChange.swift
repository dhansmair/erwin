/// What `StripLayoutState.shrink` or `grow` did to the focused window's column.
package enum ColumnChange: Equatable, Sendable {
  /// Windows moved between columns; every column kept its width.
  case changed
  /// The column was given another width: its windows are asked for it, whatever they took before.
  case resized
  /// `grow` on a window that is already a full column.
  case alreadyFull
  /// `shrink` in the last column: there is no next window to pull in.
  case nothingToPullIn
  /// `shrink` on a column holding `StripLayoutState.maxPerColumn` windows.
  case columnFull
  /// The window isn't in the list.
  case notInList
}
