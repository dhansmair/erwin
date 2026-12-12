import ErwinCore

/// A swipe along the row shown with pictures, from its first touch until the fingers lift: the
/// pictures settling after that are a `PictureSlideRun`. Until the panel covers the display
/// nothing is shown or placed; the fingers' moves only update `swipe`.
@MainActor
final class PictureSwipeRun {
  var swipe: PictureSwipe
  /// The fingers' latest travel, for the windows' swipe if the pictures can't be taken.
  var travel = 0.0
  private(set) var isCovered = false
  private var task: Task<Void, Never>?

  init(swipe: PictureSwipe) {
    self.swipe = swipe
  }

  func attach(_ task: Task<Void, Never>) {
    self.task = task
  }

  func noteCovered() {
    isCovered = true
  }

  func stop() {
    task?.cancel()
  }
}
