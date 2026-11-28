/// Where `window focus next-tab` or `prev-tab` takes the focus.
package enum TabFocus: Equatable, Sendable {
  /// Show this tab of the focused window's group.
  case tab(Int, group: WindowID)
  /// Focus another window of the list, then show this tab of its group; `nil` leaves the tab
  /// it shows.
  case window(WindowID, tab: Int?)
}
