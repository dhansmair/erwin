import ErwinCore

/// A workspace slide shown with pictures, from the moment its effect runs: the model has the
/// target workspace current, and the windows go to `finals` once the panel covers them. Until
/// they are placed, ending the slide places them.
@MainActor
final class PictureSlideRun {
  let id: Int
  let finals: [Placement]
  private(set) var isPlaced = false
  private var task: Task<Void, Never>?

  init(id: Int, finals: [Placement]) {
    self.id = id
    self.finals = finals
  }

  func attach(_ task: Task<Void, Never>) {
    self.task = task
  }

  func notePlaced() {
    isPlaced = true
  }

  func stop() {
    task?.cancel()
  }
}
