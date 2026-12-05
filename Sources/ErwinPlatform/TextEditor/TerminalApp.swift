/// A terminal app a terminal editor can run in, and how it is handed the command to run.
package struct TerminalApp: Equatable, Sendable {
  package enum Opening: Equatable, Sendable {
    /// Runs a `.command` script it is asked to open.
    case commandFile
    /// Takes the command as its arguments, after `leading`; `titleOption` (`--title=`) names the
    /// window, where the terminal has one.
    case arguments(leading: [String], titleOption: String?)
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
    TerminalApp(
      bundleID: "com.mitchellh.ghostty",
      opening: .arguments(leading: ["-e"], titleOption: "--title=")
    ),
    TerminalApp(bundleID: "com.googlecode.iterm2", opening: .commandFile),
    TerminalApp(
      bundleID: "net.kovidgoyal.kitty", opening: .arguments(leading: [], titleOption: "--title=")),
    TerminalApp(
      bundleID: "com.github.wez.wezterm",
      opening: .arguments(leading: ["start", "--"], titleOption: nil)
    ),
    TerminalApp(
      bundleID: "org.alacritty", opening: .arguments(leading: ["-e"], titleOption: "--title=")),
    terminal,
  ]
}
