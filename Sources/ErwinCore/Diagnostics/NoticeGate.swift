/// Which failure notices go out: the same notice (its key and text) posted less than `quiet` ago
/// is held back, so a hotkey held down on a failing command, or a reload repeated on the same
/// broken file, posts once; another failure of the kind goes out at once. Times are offsets on
/// any one clock.
package struct NoticeGate: Equatable, Sendable {
  package static let defaultQuiet = Duration.seconds(10)

  private struct Posted: Equatable, Sendable {
    var text: String
    var time: Duration
  }

  private let quiet: Duration
  private var lastPosted: [String: Posted] = [:]

  package init(quiet: Duration = Self.defaultQuiet) {
    self.quiet = quiet
  }

  /// Whether a notice of kind `key` saying `text` goes out at `time`; one that does starts the
  /// quiet again.
  package mutating func admits(_ key: String, saying text: String, at time: Duration) -> Bool {
    if let last = lastPosted[key], last.text == text, time - last.time < quiet { return false }
    lastPosted[key] = Posted(text: text, time: time)
    return true
  }

  /// The failure of kind `key` is over, so the next one goes out whatever it says.
  package mutating func forget(_ key: String) {
    lastPosted[key] = nil
  }
}
