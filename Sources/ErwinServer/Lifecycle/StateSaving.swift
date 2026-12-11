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
  private var isPutOff = false

  init(store: (any StateStore)?, clock: any Clock<Duration>) {
    self.store = store
    wait = Debounce(clock: clock)
  }

  /// Whether a write is already due, or there is nowhere to write.
  var isScheduled: Bool { store == nil || wait.isPending }

  /// Runs `due` `delay` from now, unless a write is already due.
  func schedule(_ due: @escaping @MainActor () -> Void) {
    guard !isScheduled else { return }
    wait.restart(after: Self.delay, then: due)
  }

  /// The write fell due while windows were moving; `takePutOff` says so once they stop.
  func putOff() {
    isPutOff = true
  }

  func takePutOff() -> Bool {
    defer { isPutOff = false }
    return isPutOff
  }

  func save(_ state: SavedState) {
    guard state != lastSaved else { return }
    lastSaved = state
    store?.save(state)
  }

  func cancel() {
    wait.cancel()
    isPutOff = false
  }
}
