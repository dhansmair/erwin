import TylerCore

/// A change in the set of windows, reported by a `WindowSystem`.
package enum WindowEvent: Equatable, Sendable {
  case created(WindowInfo)
  case updated(WindowInfo)
  /// Windows that changed at one stroke, as hiding or showing their app changes all of them. One
  /// event, so they are tiled once, not through each layout in between.
  case updatedTogether([WindowInfo])
  case destroyed(WindowID)
  /// Another tab of a tab group is shown where the window was, and takes its place, with the
  /// focus if the window had it. The window replaced is now a hidden tab, which isn't reported.
  case replaced(WindowID, with: WindowInfo)
  /// The window became a hidden tab of another window's tab group (Merge All Windows): it leaves
  /// the workspaces without having closed.
  case tabbed(WindowID)
  /// The focused window changed; `nil` when no window has focus.
  case focused(WindowID?)
}
