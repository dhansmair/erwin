/// What a trackpad swipe moves, from the actions its gesture is bound to (`GestureBindings`). The
/// overview's gesture opens and closes it. A gesture both switching and scrolling scrolls the view
/// of a workspace whose layout scrolls and switches elsewhere. While the overview is shown, the
/// workspaces' gesture moves its border and the scroll gesture scrolls the view of the card with
/// the border, where the card shows what is out of view; one that does both moves the border.
package enum SwipeRoute: Equatable, Sendable {
  case workspaces
  case view
  case overview
  /// The overview's border, along a display's row of cards.
  case overviewWorkspaces
  /// The view of the card with the border, scrolled under it.
  case overviewView
  case nothing

  /// `scrolls`: the workspace the swipe would scroll has a view to scroll; in the overview, the
  /// card with the border.
  package init(
    _ gesture: SwipeGesture, bindings: GestureBindings, axis: WorkspaceAxis, scrolls: Bool,
    isShowingOverview: Bool = false
  ) {
    let actions = bindings.actions(for: gesture, on: axis)
    let switches = actions.contains(.workspaces)
    let scrolls = scrolls && actions.contains(.scroll)
    self =
      switch (actions.contains(.overview), isShowingOverview) {
      case (true, _): .overview
      case (false, false): scrolls ? .view : switches ? .workspaces : .nothing
      case (false, true): switches ? .overviewWorkspaces : scrolls ? .overviewView : .nothing
      }
  }
}
