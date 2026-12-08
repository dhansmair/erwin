/// A failure shown to the user as a macOS notification, for something they would otherwise not
/// see: a command from a hotkey prints nowhere, and the log isn't read until something looks off.
package struct Notice: Equatable, Sendable {
  /// What a click on the notice opens.
  package enum Opening: Equatable, Sendable {
    case config
    case log
  }

  /// What failed, one kind of failure per key: a notice replaces the one with its key still on
  /// screen, and `NoticeGate` holds back a repeat.
  package var key: String
  package var title: String
  package var body: String
  package var opening: Opening

  package init(key: String, title: String, body: String, opening: Opening) {
    self.key = key
    self.title = title
    self.body = body
    self.opening = opening
  }
}
