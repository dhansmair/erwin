import CoreGraphics
import ErwinCore

/// A transition moving windows right now (a slide, a drag's preview): where every window it moves
/// must end up (`finals`), whether it runs to the end or is cut short, and where it last put
/// each, for a transition that takes over before it is done. A class, so the task moving the
/// windows records each step in place, without copying the frames on every frame.
@MainActor
final class RunningTransition {
  let id: Int
  let finals: [Placement]
  /// Whether a carry may take it over from where it has the windows (a workspace slide), rather
  /// than finish it first.
  let canBeTakenOver: Bool
  private(set) var frames: [WindowID: CGRect]
  private var task: Task<Void, Never>?

  init(id: Int, finals: [Placement], frames: [WindowID: CGRect], canBeTakenOver: Bool = false) {
    self.id = id
    self.finals = finals
    self.frames = frames
    self.canBeTakenOver = canBeTakenOver
  }

  /// The task moving the windows, cancelled by `stop()`.
  func attach(_ task: Task<Void, Never>) {
    self.task = task
  }

  var snapshot: TransitionSnapshot {
    TransitionSnapshot(finals: finals, frames: frames)
  }

  func stop() {
    task?.cancel()
  }

  /// Records that `windowID` was put at `origin` (with `size`, if it changes); returns false for
  /// a window this transition doesn't move.
  @discardableResult
  func step(_ windowID: WindowID, to origin: CGPoint, size: CGSize?) -> Bool {
    guard let frame = frames[windowID] else { return false }
    frames[windowID] = CGRect(origin: origin, size: size ?? frame.size)
    return true
  }
}
