/// What a trackpad swipe moves, from the way the fingers went and how the workspaces lie: along
/// the workspaces it switches them, across them it scrolls the view of a layout that scrolls. A
/// swipe up or down is the overview's while workspaces lie side by side.
package enum SwipeRoute: Equatable, Sendable {
  /// Which way the fingers went on the trackpad.
  package enum Way: Equatable, Sendable {
    case sideways
    case vertical
  }

  case workspaces
  case view
  case overview
  case nothing

  /// `scrolls`: the layout of the workspace the swipe is on has a view to scroll.
  package init(_ way: Way, axis: WorkspaceAxis, scrolls: Bool) {
    switch (way, axis) {
    case (.sideways, .horizontal): self = scrolls ? .view : .workspaces
    case (.sideways, .vertical): self = scrolls ? .view : .nothing
    case (.vertical, .horizontal): self = .overview
    case (.vertical, .vertical): self = .workspaces
    }
  }
}
