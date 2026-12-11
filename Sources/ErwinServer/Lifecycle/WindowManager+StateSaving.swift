import ErwinCore

/// The pacing of writing the workspaces down while erwind runs (`StateSaving`).
extension WindowManager {
  /// After a change to the model. Called at every change, a drag's steps included, so it only
  /// builds the closure when no write is due yet.
  func scheduleStateSaving() {
    guard state == .running, !stateSaving.isScheduled else { return }
    stateSaving.schedule { [weak self] in self?.saveStateWhenIdle() }
  }

  /// After a slide, a swipe, a drag or the overview ended.
  func scheduleStateSavingPutOff() {
    if stateSaving.takePutOff() { scheduleStateSaving() }
  }

  /// A slide, a swipe, a drag or the overview moves windows away from where the model puts them,
  /// so the write is put off until it ends.
  private func saveStateWhenIdle() {
    // macOS lists no windows then (`macos-behaviour.md`); the unlock's changes schedule a write.
    guard state == .running, !isScreenLocked else { return }
    guard interaction.isIdle else {
      stateSaving.putOff()
      return
    }
    stateSaving.save(snapshot())
  }
}
