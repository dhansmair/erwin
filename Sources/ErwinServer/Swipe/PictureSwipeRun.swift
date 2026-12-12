import ErwinCore

/// A swipe between workspaces shown with pictures, from its first touch until the fingers lift:
/// the pictures settling after that are a `PictureSlideRun`. Until the panel covers the display
/// nothing is shown or placed; the fingers' moves only update `swipe`.
@MainActor
final class PictureSwipeRun {
  private(set) var swipe: PictureSwipe
  /// The fingers' latest travel, for the swipe it falls back to if the pictures can't be taken.
  private(set) var travel = 0.0
  private(set) var isCovered = false
  private var task: Task<Void, Never>?

  init(swipe: PictureSwipe) {
    self.swipe = swipe
  }

  func attach(_ task: Task<Void, Never>) {
    self.task = task
  }

  func move(travel: Double, distance: Double) {
    self.travel = travel
    swipe.move(travel: travel, distance: distance)
  }

  /// The panel is up: the pictures start where the fingers are now.
  func noteCovered() {
    isCovered = true
    swipe.startDrawing()
  }

  func step() -> PictureSwipe.Step {
    swipe.step()
  }

  func stop() {
    task?.cancel()
  }
}
