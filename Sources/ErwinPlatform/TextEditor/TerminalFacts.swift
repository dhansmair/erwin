/// What macOS says about the terminals, from which the one the user prefers is guessed: macOS has
/// no setting for a default terminal.
package struct TerminalFacts: Equatable, Sendable {
  package var commandScriptHandler: String?
  package var running: Set<String>
  package var installed: Set<String>

  package init(
    commandScriptHandler: String? = nil, running: Set<String> = [], installed: Set<String> = []
  ) {
    self.commandScriptHandler = commandScriptHandler
    self.running = running
    self.installed = installed
  }

  /// A known terminal other than Terminal.app opening `.command` scripts was chosen on purpose, so
  /// it wins; an unknown handler is ignored, as it is often an editor set to show scripts (BBEdit,
  /// VS Code). Else a known terminal that runs, else one that is installed.
  package var preferred: TerminalApp {
    let chosen = TerminalApp.known.first {
      $0.bundleID == commandScriptHandler && $0 != .terminal
    }
    return chosen
      ?? TerminalApp.known.first { running.contains($0.bundleID) }
      ?? TerminalApp.known.first { installed.contains($0.bundleID) }
      ?? .terminal
  }
}
