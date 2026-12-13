import ErwinProtocol

/// Who tells the user that a command failed. In a terminal, the error `erwin` prints is enough.
/// From a hotkey (skhd, Karabiner, Raycast) nothing shows what it prints, so erwind posts the
/// error as a notification, or `erwin` posts one itself when erwind isn't there to.
package enum FailureReport: Equatable, Sendable {
  /// What sending the command came to.
  package enum Outcome: Equatable, Sendable {
    case answered(Response)
    case serverNotRunning
  }

  case none
  /// Send this request, which asks erwind to post the notice.
  case byServer(Request)
  /// Post a notification from `erwin` itself.
  case here(title: String, body: String)

  /// `command` is the command as given, without `erwin`; `isTerminal`, whether its error output
  /// is read in a terminal.
  package static func choose(after outcome: Outcome, command: String, isTerminal: Bool) -> Self {
    guard !isTerminal else { return .none }
    switch outcome {
    case .answered(.error(let message)):
      return .byServer(.notice(command: command, error: message))
    case .answered:
      return .none
    case .serverNotRunning:
      return .here(
        title: "erwind isn't running",
        body: "`erwin \(command)` needs it. Start it with `erwin start`.")
    }
  }
}
