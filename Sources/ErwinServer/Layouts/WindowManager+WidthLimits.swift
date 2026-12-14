import ErwinCore

/// The pacing of following a window that takes another width than asked (`WidthRetile`).
extension WindowManager {
  /// On a copy of the model: every write to it updates the indicator, and most placements teach
  /// nothing.
  func learnWidths(asked: [Placement], landed: [Placement]) {
    var learned = model
    guard isTiling,
      LayoutController(context: context).learnWidths(asked: asked, landed: landed, model: &learned)
    else { return }
    model = learned
    scheduleWidthRetile()
  }

  /// Again when the interaction ends, if a retile is still due.
  func scheduleWidthRetile() {
    widthRetile.schedule { [weak self] in self?.retileForLearnedWidths() }
  }

  private func retileForLearnedWidths() {
    guard widthRetile.isDue, interaction.isIdle else { return }
    widthRetile.done()
    guard isTiling else { return }
    log.info("workspace retiling - windows took other widths than asked")
    run([.reconcile()])
  }
}
