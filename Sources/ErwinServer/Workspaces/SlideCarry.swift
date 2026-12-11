import ErwinCore

/// A window a workspace slide carries into its slot, over the page: where it is, and the display
/// it comes from, if another, whose windows then close the gap with the page.
struct SlideCarry {
  let window: Placement
  let source: DisplayInfo?

  init(window: Placement, from source: DisplayInfo? = nil) {
    self.window = window
    self.source = source
  }
}
