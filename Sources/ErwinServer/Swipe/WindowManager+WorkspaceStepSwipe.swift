import CoreGraphics
import ErwinCore

/// A swipe between workspaces lying one above the other: with pictures they follow the fingers
/// (`WindowManager+PictureSwipe`); without, it switches as the command does, once the fingers
/// lift. `SwipeController` decides how it begins, `WorkspaceStepSwipe` how it ends.
extension WindowManager {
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
