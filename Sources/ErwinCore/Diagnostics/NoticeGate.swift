/// Which failure notices go out: a notice with a key posted less than `quiet` ago is held back,
/// so a hotkey held down on a failing command, or a reload repeated while the file is still
/// broken, posts once. Times are offsets on any one clock.
package struct NoticeGate: Equatable, Sendable {
  package static let defaultQuiet = Duration.seconds(10)

  private let quiet: Duration
  private var lastPosted: [String: Duration] = [:]

  package init(quiet: Duration = Self.defaultQuiet) {
    self.quiet = quiet
  }

  /// Whether a notice with `key` goes out at `time`; one that does starts the quiet again.
  package mutating func admits(_ key: String, at time: Duration) -> Bool {
    if let last = lastPosted[key], time - last < quiet { return false }
    lastPosted[key] = time
    return true
  }
}
