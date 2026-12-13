/// What a trackpad swipe moves, from the way the fingers went and how the workspaces lie: along
/// the workspaces it switches them, across them it scrolls the view of a layout that scrolls. A
/// swipe up or down is the overview's while workspaces lie side by side. While the overview is
/// shown, a swipe along the workspaces moves its border; across them it scrolls the view of the
/// card with the border on the vertical axis, where the cards show what is out of view, and
/// otherwise does nothing but close it, where that is a swipe down.
package enum SwipeRoute: Equatable, Sendable {
  package enum Way: Equatable, Sendable {
    /// `scrolls`: the layout of the workspace the swipe is on has a view to scroll.
    case sideways(scrolls: Bool)
    case vertical
  }

  case workspaces
  case view
  case overview
  /// The overview's border, along a display's row of cards.
  case overviewWorkspaces
  /// The view of the card with the border, scrolled under it.
  case overviewView
  case nothing

  package init(_ way: Way, axis: WorkspaceAxis, isShowingOverview: Bool = false) {
    self = isShowingOverview ? Self.inOverview(way, axis: axis) : Self.outside(way, axis: axis)
  }

  private static func outside(_ way: Way, axis: WorkspaceAxis) -> Self {
    switch (way, axis) {
    case (.sideways(let scrolls), .horizontal): scrolls ? .view : .workspaces
    case (.sideways(let scrolls), .vertical): scrolls ? .view : .nothing
    case (.vertical, .horizontal): .overview
    case (.vertical, .vertical): .workspaces
    }
  }

  private static func inOverview(_ way: Way, axis: WorkspaceAxis) -> Self {
    switch (way, axis) {
    case (.sideways, .horizontal), (.vertical, .vertical): .overviewWorkspaces
    case (.vertical, .horizontal): .overview
    case (.sideways(let scrolls), .vertical): scrolls ? .overviewView : .nothing
    }
  }
}
