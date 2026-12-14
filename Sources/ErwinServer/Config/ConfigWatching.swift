import ErwinConfig

/// Reloads the config once a save is over, and only when what the file says changed: a save
/// without an edit keeps what `config set` changed.
@MainActor
final class ConfigWatching {
  /// An editor writes a save in several steps (a new file, a rename); one reload follows them.
  static let delay: Duration = .milliseconds(150)

  private let wait: Debounce
  /// What the file said when it was last read; `nil` before the first read.
  private var lastRead: ConfigLoad?

  init(clock: any Clock<Duration>) {
    wait = Debounce(clock: clock)
  }

  /// Runs `due` once the file has been quiet for `delay`.
  func schedule(_ due: @escaping @MainActor () -> Void) {
    wait.restart(after: Self.delay, then: due)
  }

  func remember(_ load: ConfigLoad) {
    lastRead = load
  }

  func hasChanged(_ load: ConfigLoad) -> Bool {
    load != lastRead
  }
}
