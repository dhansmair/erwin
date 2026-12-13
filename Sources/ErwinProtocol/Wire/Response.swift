import ErwinCore

/// The server's reply to a `Request`.
package enum Response: Codable, Equatable, Sendable {
  case pong
  /// The command succeeded and there is nothing to report.
  case ok
  /// The command succeeded; the text is for the user.
  case message(String)
  case windows([WindowInfo])
  case status(ServerStatus)
  /// The answer to `debugAt`.
  case pointer(PointerDiagnosis)
  /// The answer to `debugWindows`.
  case drift(WindowDrift)
  /// The command had nothing to act on, as in "no window to focus": it failed, but nothing needs
  /// fixing.
  case declined(String)
  case error(String)
}
