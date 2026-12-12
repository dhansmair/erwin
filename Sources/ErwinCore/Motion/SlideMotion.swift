/// How the windows of a workspace switch get where they are going: slid along the row of
/// workspaces, or put there at once.
package enum SlideMotion: Equatable, Sendable {
  /// Out of view towards the opposite side of `ScrollDirection`, in from the other.
  case slides(ScrollDirection)
  /// Straight to the end. Windows can't move vertically (`Parking`), so on the vertical axis this
  /// is the only way.
  case jumps

  /// Switching to the `direction` neighbour of workspaces lying along `axis`.
  package init(_ direction: ScrollDirection, along axis: WorkspaceAxis) {
    switch axis {
    case .horizontal: self = .slides(direction)
    case .vertical: self = .jumps
    }
  }
}
