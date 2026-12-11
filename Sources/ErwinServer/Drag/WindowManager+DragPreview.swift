import CoreGraphics
import ErwinCore

/// Moving the windows the drag preview shows somewhere else, over `animations.drag-preview`.
extension WindowManager {
  /// Returns how many windows could not be placed. A preview still under way hands its windows
  /// over where they are; each goes on from there, to its new place or to the one it was going
  /// to.
  @discardableResult
  func preview(_ placements: [Placement], over duration: Duration) -> Int {
    // Each move of the pointer asks again; while the target stays the same there is nothing new.
    guard !placements.isEmpty else { return 0 }
    let running = drag?.preview
    running?.stop()
    drag?.preview = nil
    let registry = registry
    let frame: (WindowID) -> CGRect? = { running?.frames[$0] ?? registry.window(withID: $0)?.frame }
    let transition = Transition(
      handingOver: running?.finals ?? [], to: placements, from: frame, duration: duration)
    // A window with no frame known yet has nowhere to slide from: it goes straight in.
    let unplaced = place(placements.filter { frame($0.id) == nil })
    let animator = animator.over(duration)
    guard drag != nil, animator.stepCount > 0, !transition.tracks.isEmpty else {
      return unplaced + place(transition.finals)
    }
    drag?.previewCount += 1
    let preview = RunningTransition(
      id: drag?.previewCount ?? 0, finals: transition.finals, frames: transition.startFrames)
    preview.attach(
      Task { [weak self, weak preview] in
        let frameStarted: () -> Void = { self?.mover.frameStarted() }
        let move: (WindowID, CGPoint, CGSize?) -> Void = { windowID, origin, size in
          guard let preview else { return }
          self?.stepPreview(preview, windowID, to: origin, size: size)
        }
        let isComplete = await animator.run(
          transition.tracks, frameStarted: frameStarted, move: move)
        if isComplete, let preview { self?.completePreview(preview.id) }
      })
    drag?.preview = preview
    return 0
  }

  /// Stops the preview and leaves its windows where they are, for whoever takes them over.
  func stopPreview() -> RunningTransition? {
    guard let running = drag?.preview else { return nil }
    drag?.preview = nil
    running.stop()
    return running
  }

  /// Stops the preview's windows where it would have left them.
  func finishPreview() {
    guard let running = drag?.preview else { return }
    drag?.preview = nil
    running.stop()
    place(running.finals)
  }

  /// A step of a preview that is still the drag's: one taken over has stopped moving windows.
  private func stepPreview(
    _ preview: RunningTransition, _ windowID: WindowID, to origin: CGPoint, size: CGSize?
  ) {
    guard drag?.preview === preview, preview.step(windowID, to: origin, size: size) else { return }
    nudge(windowID, to: origin, size: size)
  }

  private func completePreview(_ id: Int) {
    guard let running = drag?.preview, running.id == id else { return }
    drag?.preview = nil
    place(running.finals)
  }
}
