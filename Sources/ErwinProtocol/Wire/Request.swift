import ErwinCore
import Foundation

/// A command sent from the `erwin` client to the `erwind` server.
package enum Request: Codable, Equatable, Sendable {
  case ping
  /// Asks the server about itself: pid, binary, config, tiling.
  case status
  case list
  /// Reads the config file again and applies it, dropping what `configSet` changed.
  case reload
  /// Asks for a setting, or a table of them, by its dotted name; `nil` asks for the whole config.
  case configGet(String?)
  /// Changes one setting until erwind stops or the config is reloaded. The server parses both
  /// the name and the value, as the config file has them.
  case configSet(name: String, value: String)
  /// Opens the config file in an editor, as the menu's Open config does.
  case configEdit
  case retile
  case tiling(TilingMode)
  /// Shows or hides the overview of every display's workspaces.
  case overview(OverviewMode)
  /// Focuses the next, previous or first window; `prev` and `next` reach as far as `within`,
  /// the workspace when it is `nil`. Optional, so a request from a client that doesn't send it
  /// still decodes, and one that leaves it out is sent as before.
  case focus(ListTarget, within: StepScope? = nil)
  /// Shows the tab beside the shown one in the focused window's tab group, or past the group's
  /// last or first tab, focuses the next or previous window, reaching as far as `within` (the
  /// workspace when it is `nil`, optional for the same reason as on `focus`).
  case focusTab(TabTarget, within: StepScope? = nil)
  /// Focuses the window on that side of the focused one.
  case focusSide(Side)
  /// Moves the focused window to that side.
  case move(Side)
  case swap(ListTarget)
  /// Moves the focused window from the stack into the master section of `tall`.
  case promote
  /// Moves the focused window from the master section of `tall` to the stack.
  case demote
  case layout(LayoutChoice)
  /// Brings one more window to the focused one: in the strip, full to half, then one more window
  /// in the column.
  case shrink
  /// The opposite of `shrink`: makes room around the focused window.
  case grow
  /// Changes the master column's share of the width by this amount.
  case ratio(Double)
  /// Floats the focused window (`on`), tiles it again (`off`), or switches between the two.
  case float(FloatMode)
  /// Closes the focused window, as its close button does: the app keeps running.
  case close
  /// Switches to another workspace; `prev` and `next` reach as far as `within`, the display when
  /// it is `nil`.
  case workspace(WorkspaceTarget, within: StepScope? = nil)
  /// Sends the focused window to another workspace; with `follow`, the view goes along. `prev`
  /// and `next` reach as far as `within`, the display when it is `nil`.
  case moveToWorkspace(WorkspaceTarget, follow: Bool, within: StepScope? = nil)
  /// Makes another display the focused one, focusing its current workspace.
  case display(DisplayTarget)
  /// Sends the focused window to another display's current workspace; with `follow`, the focus
  /// goes along.
  case moveToDisplay(DisplayTarget, follow: Bool)
  /// Moves the focused display's current workspace, with its windows, to another display.
  case moveWorkspaceToDisplay(DisplayTarget)
  /// Asks what erwind sees and would do at a point on screen; `nil` until the client fills in
  /// where the pointer is.
  case debugAt(CGPoint?)
  /// Asks where erwind's picture of the windows differs from what macOS reports right now.
  case debugWindows
  /// A command failed where nobody saw its error (from a hotkey, not a terminal): erwind shows it
  /// as a notification. `command` is the command as given, such as `workspace focus 9`.
  case notice(command: String, error: String)
}
