import CoreGraphics
import ErwinCore

/// A sideways swipe in the overview on the vertical axis, scrolling the view of the card with
/// the border (`OverviewController+ViewSwipe`).
extension WindowManager {
  /// Whether a sideways swipe at `location` in the shown overview has a view to scroll.
  func overviewCardScrolls(at location: CGPoint) -> Bool {
    guard let overviewSelection else { return false }
    return OverviewController(context: context).borderedCardScrolls(
      at: location, selection: overviewSelection, model: model)
  }

  func beginOverviewViewSwipe(at location: CGPoint) {
    guard let selection = overviewSelection,
      let swipe = OverviewController(context: context).beginViewSwipe(
        at: location, selection: selection, model: model)
    else {
      log.debug("overview swipe skipped - across the workspaces - off, or nowhere to scroll")
      return
    }
    overviewViewSwipe = swipe
  }

  /// Each move only redraws erwind's own panels, so it needs no pacing.
  func moveOverviewViewSwipe(to travel: Double) {
    guard var swipe = overviewViewSwipe else { return }
    let effect = OverviewController(context: context).moveViewSwipe(&swipe, travel: travel)
    overviewViewSwipe = swipe
    run([effect])
  }

  /// Setting the view at the end moves the current workspace's windows: a command, as a scroll
  /// outside the overview is.
  func endOverviewViewSwipe(velocity: Double) {
    guard let swipe = overviewViewSwipe else { return }
    overviewViewSwipe = nil
    if let failure = beginCommand(keepingOverview: true) {
      log.warning("overview swipe failed - \(failure)")
      run([OverviewController(context: context).abandonViewSwipe(swipe)])
      return
    }
    let decision = OverviewController(context: context).endViewSwipe(
      swipe, velocity: velocity, model: &model)
    log.info("overview swipe ended - across the workspaces - \(decision.summary ?? "stayed")")
    run(decision.effects)
  }

  func abandonOverviewViewSwipe() {
    guard let swipe = overviewViewSwipe else { return }
    overviewViewSwipe = nil
    run([OverviewController(context: context).abandonViewSwipe(swipe)])
  }
}
