import CoreGraphics
import ErwinCore

/// A swipe up or down between workspaces lying one above the other: with pictures they follow
/// the fingers (`WindowManager+PictureSwipe`); without, it switches as the command does, once
/// the fingers lift. `SwipeController` decides how it begins, `WorkspaceStepSwipe` how it ends.
extension WindowManager {
  /// A swipe up or down is the overview's while workspaces lie side by side, and switches them
  /// when they lie one above the other, in the overview as well. Its later updates go to the one
  /// it began.
  func applyVertical(_ update: SwipeUpdate, at location: CGPoint) {
    switch update {
    case .verticalBegan(let direction):
      switch SwipeController(context: context).route(
        vertical: true, at: location, isShowingOverview: isShowingOverview, model: model)
      {
      case .overview: beginOverviewSwipe(direction)
      case .overviewWorkspaces: beginOverviewRowSwipe(at: location)
      case .workspaces: beginVerticalSwipe(at: location)
      case .view, .overviewView, .nothing, nil:
        log.debug("swipe up or down skipped - off, a drag runs, or no other workspace")
      }
    case .verticalMoved(let travel): moveVertical(travel)
    case .verticalEnded(let velocity): endVertical(velocity)
    case .began, .moved, .ended: break
    }
  }

  private func moveVertical(_ travel: Double) {
    if overviewRowSwipe != nil {
      moveOverviewRowSwipe(to: travel)
    } else if pictureSwipe != nil {
      movePictureSwipe(to: travel)
    } else if workspaceStepSwipe != nil {
      workspaceStepSwipe?.move(travel: travel)
    } else {
      moveOverviewSwipe(to: travel)
    }
  }

  private func endVertical(_ velocity: Double) {
    if overviewRowSwipe != nil {
      endOverviewRowSwipe(velocity: velocity)
    } else if pictureSwipe != nil {
      endPictureSwipe(velocity: velocity)
    } else if workspaceStepSwipe != nil {
      endWorkspaceStepSwipe(velocity: velocity)
    } else {
      endOverviewSwipe(velocity: velocity)
    }
  }

  private func beginVerticalSwipe(at location: CGPoint) {
    guard !isShowingOverview, overviewSwipe == nil else {
      log.info("workspace swipe skipped - the overview is shown")
      return
    }
    endSlideOrSwipe()
    let (start, effects) = SwipeController(context: context).begin(
      .workspaces, at: location, model: &model)
    run(effects)
    begin(start)
  }

  func endWorkspaceStepSwipe(velocity: Double) {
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
