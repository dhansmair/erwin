import ErwinCore

/// The pacing of following a window that takes another width than asked (`WidthRetile`).
extension WindowManager {
  /// On a copy of the model: every write to it updates the indicator, and most placements teach
  /// nothing.
  func learnWidths(asked: [Placement], landed: [Placement]) {
    var learned = model
    guard isTiling,
      LayoutController(context: context).learnWidths(
        asked: asked, landed: landed, crossing: mover.crossing, model: &learned)
    else { return }
    model = learned
    scheduleWidthRetile()
  }

  /// A report outside a window's limits shows one of them came from a size its app reported
  /// before it took the one asked for. Checked at every report, so the model is written only then.
  func checkWidthLimits(against window: WindowInfo) {
    let controller = LayoutController(context: context)
    guard isTiling, controller.contradictsWidthLimits(window, in: model) else { return }
    if controller.distrustWidthLimits(of: window, model: &model) { scheduleWidthRetile() }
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
