/// What a trackpad gesture can be bound to.
package enum GestureAction: String, CaseIterable, Hashable, Sendable {
  /// Switch between the workspaces of the display under the pointer.
  case workspaces
  /// Scroll the view of a layout that scrolls.
  case scroll
  /// Show or hide the overview.
  case overview

  /// The direction of a gesture bound without one: along the workspaces for switching them, the
  /// way the strip runs for scrolling, and up and down, the way it opens, for the overview.
  package func direction(on axis: WorkspaceAxis) -> SwipeGesture.Direction {
    switch self {
    case .workspaces: axis == .vertical ? .vertical : .horizontal
    case .scroll: .horizontal
    case .overview: .vertical
    }
  }
}
