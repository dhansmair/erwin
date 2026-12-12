import CoreGraphics
import ErwinCore

/// A swipe up or down between workspaces lying one above the other: it switches as the command
/// does, once the fingers lift. `SwipeController` decides how it begins, `WorkspaceStepSwipe`
/// how it ends.
extension WindowManager {
  /// A swipe up or down is the overview's while workspaces lie side by side, and switches them
  /// when they lie one above the other. Its later updates go to the one it began.
  func applyVertical(_ update: SwipeUpdate, at location: CGPoint) {
    switch update {
    case .verticalBegan(let direction):
      switch SwipeRoute(.vertical, axis: config.workspaces.axis, scrolls: false) {
      case .overview: beginOverviewSwipe(direction)
      case .workspaces: beginWorkspaceStepSwipe(at: location)
      case .view, .nothing: break
      }
    case .verticalMoved(let travel):
      if workspaceStepSwipe != nil {
        workspaceStepSwipe?.move(travel: travel)
      } else {
        moveOverviewSwipe(to: travel)
      }
    case .verticalEnded(let velocity):
      if workspaceStepSwipe != nil {
        endWorkspaceStepSwipe(velocity: velocity)
      } else {
        endOverviewSwipe(velocity: velocity)
      }
    case .began, .moved, .ended: break
    }
  }

  private func beginWorkspaceStepSwipe(at location: CGPoint) {
    guard !isShowingOverview, overviewSwipe == nil else {
      log.info("workspace swipe skipped - the overview is shown")
      return
    }
    endSlideOrSwipe()
    workspaceStepSwipe = SwipeController(context: context).beginSteps(at: location, model: &model)
    if workspaceStepSwipe == nil {
      log.debug("workspace swipe skipped - swiping is off, a drag runs, or no other workspace")
    }
  }

  private func endWorkspaceStepSwipe(velocity: Double) {
    guard let swipe = workspaceStepSwipe else { return }
    workspaceStepSwipe = nil
    guard let direction = swipe.end(velocity: velocity, distance: config.gestures.swipeDistance)
    else {
      log.info("workspace swipe ended - stayed")
      return
    }
    log.info("workspace swipe ended - \(direction)")
    if case .error(let message) = switchWorkspace(direction == .next ? .next : .prev) {
      log.warning("workspace swipe failed - \(message)")
    }
  }
}
