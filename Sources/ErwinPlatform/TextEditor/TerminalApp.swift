/// A terminal app a terminal editor can run in, and how it is handed the command to run.
package struct TerminalApp: Equatable, Sendable {
  package enum Opening: Equatable, Sendable {
    /// Runs a `.command` script it is asked to open.
    case commandFile
    /// Takes the command as its arguments, after these.
    case arguments([String])
  }

  package let bundleID: String
  package let opening: Opening

  package init(bundleID: String, opening: Opening) {
    self.bundleID = bundleID
    self.opening = opening
  }

  package static let terminal = TerminalApp(bundleID: "com.apple.Terminal", opening: .commandFile)

  /// In the order they are preferred when several run or are installed. Terminal.app comes last:
  /// every Mac has it, so it says least about what the user picked.
  package static let known: [TerminalApp] = [
    TerminalApp(bundleID: "com.mitchellh.ghostty", opening: .arguments(["-e"])),
    TerminalApp(bundleID: "com.googlecode.iterm2", opening: .commandFile),
    TerminalApp(bundleID: "net.kovidgoyal.kitty", opening: .arguments([])),
    TerminalApp(bundleID: "com.github.wez.wezterm", opening: .arguments(["start", "--"])),
    TerminalApp(bundleID: "org.alacritty", opening: .arguments(["-e"])),
    terminal,
  ]
}
