import ErwinCore
import ErwinProtocol

/// Who tells the user that a command failed. In a terminal, the error `erwin` prints is enough.
/// From a hotkey (skhd, Karabiner, Raycast) nothing shows what it prints, so erwind posts the
/// error as a notification, or `erwin` posts one itself when erwind can't.
package indirect enum FailureReport: Equatable, Sendable {
  /// What was run.
  package enum Command: Equatable, Sendable {
    case request(Request)
    case daemon(DaemonCommand)
  }

  /// What running it came to.
  package enum Outcome: Equatable, Sendable {
    case answered(Response)
    case serverNotRunning
    /// The request went wrong on the way: no answer in time, or one this `erwin` can't read.
    case failed(String)
  }

  case none
  /// Send this request, which asks erwind to post the notice; if that doesn't come back `.ok`,
  /// post `fallback` here.
  case byServer(Request, fallback: Self)
  /// Post a notification from `erwin` itself.
  case here(title: String, body: String)

  /// `text` is the command as given, without `erwin`; `isTerminal`, whether its error output
  /// is read in a terminal.
  package static func choose(
    after outcome: Outcome, of command: Command, text: String, isTerminal: Bool
  ) -> Self {
    guard !isTerminal, !command.isQuery else { return .none }
    let failed = { (error: String) in
      Self.here(title: "Command failed: erwin \(text)", body: error)
    }
    switch (outcome, command) {
    case (.answered(.error(let message)), .request):
      return .byServer(.notice(command: text, error: message), fallback: failed(message))
    case (.answered(.error(let message)), .daemon):
      return failed(message)
    case (.answered, _):
      return .none
    case (.serverNotRunning, _):
      return .here(
        title: "erwind isn't running", body: "erwin \(text) needs it. Start it with erwin start.")
    case (.failed(let message), _):
      return failed(message)
    }
  }

  /// Whether a notice posted here repeats the one posted `elapsed` ago, which said `last`: like
  /// erwind's `NoticeGate`, the same text is held back for a while, so a script that keeps
  /// running a command while erwind is stopped doesn't post each time.
  package static func repeats(_ text: String, last: String, elapsed: Duration) -> Bool {
    text == last && elapsed < NoticeGate.defaultQuiet
  }
}

extension FailureReport.Command {
  /// Asks about erwind and the windows rather than changing anything: scripts run these, often
  /// many times a minute (a status bar), and a hotkey doesn't.
  fileprivate var isQuery: Bool {
    switch self {
    case .daemon(let command): command == .status
    case .request(let request):
      switch request {
      case .ping, .status, .list, .configGet, .debugAt, .debugWindows: true
      case .reload, .configSet, .configEdit, .retile, .tiling, .overview, .focus, .focusTab,
        .focusSide, .move,
        .swap, .promote, .demote, .layout, .shrink, .grow, .ratio, .float, .close, .workspace,
        .moveToWorkspace, .display, .moveToDisplay, .moveWorkspaceToDisplay, .notice:
        false
      }
    }
  }
}
