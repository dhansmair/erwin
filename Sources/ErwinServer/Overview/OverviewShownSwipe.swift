import ErwinCore

/// A swipe running while the overview is shown: the workspaces' gesture moves a border, the
/// scroll gesture scrolls the view of the card with the border.
enum OverviewShownSwipe {
  case row(OverviewRowSwipe)
  case view(OverviewViewSwipe)
}
