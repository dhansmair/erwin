import Foundation

/// How a file is opened in the user's editor when the config names none.
package enum EditorLaunch: Equatable, Sendable {
  /// An editor with windows of its own, run as it is.
  case direct(editor: String)
  case inTerminal(TerminalApp, editor: String)
  case defaultTextEditor

  /// What runs it: one process, after writing `script` to the script path if it is set.
  package struct Invocation: Equatable, Sendable {
    package let arguments: [String]
    package let script: String?
  }

  /// `editor` is `$VISUAL` or `$EDITOR`, a shell command that may hold arguments (`code --wait`).
  package static func choose(editor: String?, terminals: TerminalFacts) -> Self {
    guard let editor = editor?.trimmingCharacters(in: .whitespaces), !editor.isEmpty else {
      return .defaultTextEditor
    }
    if isGraphical(editor) { return .direct(editor: editor) }
    return .inTerminal(terminals.preferred, editor: editor)
  }

  /// The editor runs in the user's login shell, interactive so that `.zshrc` is read too: erwind
  /// started at login, and a terminal started by `open`, don't have the `PATH` that finds it. The
  /// path is quoted into the command rather than passed as `$1`, which fish doesn't read. The
  /// window is titled after the editor and the file (`nvim ~/.config/erwin/erwin.toml`), not the
  /// shell.
  package func invocation(path: String, shell: String, scriptPath: String, home: String)
    -> Invocation
  {
    switch self {
    case .defaultTextEditor:
      // The default text editor rather than the file type's handler: a `.toml` file often has
      // none, or an IDE.
      return Invocation(arguments: ["/usr/bin/open", "-t", path], script: nil)
    case .direct(let editor):
      return Invocation(
        arguments: [shell, "-lic", editor + " " + Self.quoted(path)], script: nil)
    case .inTerminal(let terminal, let editor):
      let command = [shell, "-lic", "exec " + editor + " " + Self.quoted(path)]
      let title = editor + " " + Self.abbreviated(path, home: home)
      switch terminal.opening {
      case .commandFile:
        let script =
          "#!/bin/sh\nrm -f -- \"$0\"\nprintf '\\033]0;%s\\007' " + Self.quoted(title) + "\nexec "
          + command.map(Self.quoted).joined(separator: " ") + "\n"
        return Invocation(
          arguments: ["/usr/bin/open", "-b", terminal.bundleID, scriptPath], script: script)
      case .arguments(let leading, let titleOption):
        let titled = titleOption.map { [$0 + title] } ?? []
        return Invocation(
          arguments: ["/usr/bin/open", "-n", "-b", terminal.bundleID, "--args"] + titled + leading
            + command,
          script: nil)
      }
    }
  }

  private static func abbreviated(_ path: String, home: String) -> String {
    guard !home.isEmpty, path.hasPrefix(home + "/") else { return path }
    return "~" + path.dropFirst(home.count)
  }

  private static let graphicalEditors: Set<String> = [
    "bbedit", "code", "cursor", "mate", "open", "subl", "zed",
  ]

  private static func isGraphical(_ editor: String) -> Bool {
    guard let program = editor.split(separator: " ").first?.split(separator: "/").last else {
      return false
    }
    return graphicalEditors.contains(String(program))
  }

  private static func quoted(_ word: String) -> String {
    "'" + word.replacingOccurrences(of: "'", with: #"'\''"#) + "'"
  }
}
