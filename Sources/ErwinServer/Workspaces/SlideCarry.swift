import ErwinCore

/// A window a workspace slide carries into its slot, over the page: where it is, and, coming
/// from another display, that display and the windows left there, where they are, to close the
/// gap with the page.
struct SlideCarry {
  let window: Placement
  var source: DisplayInfo?
  var left: [Placement] = []
}
