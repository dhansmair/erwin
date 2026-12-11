import ErwinCore

/// The pacing of writing the workspaces down while erwind runs (`StateSaving`).
extension WindowManager {
  /// After a change to the model, and when a slide, a swipe, a drag or the overview ends. Called
  /// at every change, a drag's steps included, so it only builds the closure when no write is due.
  func scheduleStateSaving() {
    guard state == .running, stateSaving.isEnabled, !stateSaving.isScheduled else { return }
    stateSaving.schedule { [weak self] in self?.saveStateWhenQuiet() }
  }

  private func saveStateWhenQuiet() {
    guard state == .running else { return }
    // macOS lists no windows while the screen is locked (`macos-behaviour.md`), and nothing says
    // when it is unlocked, so the write tries again.
    guard !isScreenLocked else {
      scheduleStateSaving()
      return
    }
    // Windows are away from where the model puts them; the write follows when the interaction
    // ends.
    guard interaction.isIdle else { return }
    stateSaving.saveIfChanged(snapshot())
  }
}
