/// What macOS says about the terminals, from which the one the user prefers is guessed: macOS has
/// no setting for a default terminal.
package struct TerminalFacts: Equatable, Sendable {
  /// The app that opens `.command` scripts.
  package var scriptHandler: String?
  package var running: Set<String>
  package var installed: Set<String>

  package init(scriptHandler: String? = nil, running: Set<String> = [], installed: Set<String> = [])
  {
    self.scriptHandler = scriptHandler
    self.running = running
    self.installed = installed
  }

  /// A script handler other than Terminal.app was chosen on purpose, so it wins; else a known
  /// terminal that runs, else one that is installed.
  package var preferred: TerminalApp {
    if let scriptHandler, scriptHandler != TerminalApp.terminal.bundleID {
      return TerminalApp(bundleID: scriptHandler, opening: .commandFile)
    }
    return TerminalApp.known.first { running.contains($0.bundleID) }
      ?? TerminalApp.known.first { installed.contains($0.bundleID) }
      ?? .terminal
  }
}
