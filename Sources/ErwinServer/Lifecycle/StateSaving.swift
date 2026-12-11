import ErwinCore

/// Writes the workspaces down while erwind runs, so a start after a crash or `kill -9` carries on
/// from them: a while after the model changes, and only when they changed since the last write.
@MainActor
final class StateSaving {
  /// How long after a change the workspaces are written down: a burst of changes (a drag's
  /// steps, windows opening at login) makes one write.
  static let delay: Duration = .seconds(2)

  private let store: (any StateStore)?
  private let wait: Debounce
  private var lastSaved: SavedState?

  init(store: (any StateStore)?, clock: any Clock<Duration>) {
    self.store = store
    wait = Debounce(clock: clock)
  }

  var isEnabled: Bool { store != nil }
  var isScheduled: Bool { wait.isPending }

  /// Runs `due` `delay` from now, unless a write is already due.
  func schedule(_ due: @escaping @MainActor () -> Void) {
    guard isEnabled, !isScheduled else { return }
    wait.restart(after: Self.delay, then: due)
  }

  /// Writes `state` unless it is the one last written.
  func saveIfChanged(_ state: SavedState) {
    guard state != lastSaved else { return }
    save(state)
  }

  /// Writes `state` whatever was written before: at a stop or a hand-over, the file says when.
  func save(_ state: SavedState) {
    guard let store else { return }
    lastSaved = store.save(state) ? state : nil
  }

  func cancel() {
    wait.cancel()
    lastSaved = nil
  }
}
