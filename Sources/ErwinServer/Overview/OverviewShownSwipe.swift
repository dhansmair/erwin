import ErwinCore

/// A swipe running while the overview is shown: along the workspaces it moves a border, across
/// them on the vertical axis it scrolls the view of the card with the border.
enum OverviewShownSwipe {
  case row(OverviewRowSwipe)
  case view(OverviewViewSwipe)
}
