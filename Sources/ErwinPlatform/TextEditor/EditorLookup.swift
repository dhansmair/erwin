import Foundation

/// Which editor the user's login shell names, or else which one they installed: erwind started at
/// login doesn't have the variables a shell's startup files set.
package enum EditorLookup {
  package enum Found: Equatable, Sendable {
    /// By `$VISUAL` or `$EDITOR`.
    case named(String)
    case installed(String)

    package var editor: String {
      switch self {
      case .named(let editor), .installed(let editor): editor
      }
    }
  }

  /// Terminal editors no one has without installing them. vim, vi and nano come with macOS, so
  /// having them says nothing, and someone who never chose vim would be left in it. Not emacs:
  /// the one the Emacs.app cask installs opens a window of its own, leaving the terminal empty.
  package static let installable = ["nvim", "hx", "micro", "kak"]

  static let marker = "erwin-editor-lookup"

  /// Run by the login shell. Its answer follows the marker; `command -v` prints the path of each
  /// editor installed, one name each, as POSIX defines it for one and fish takes one.
  package static let query =
    #"echo \#(marker); echo "$VISUAL"; echo "$EDITOR"; "#
    + installable.map { "command -v \($0); " }.joined()

  /// How much of the end of the output a caller keeps, so that the pipe can't fill up. Far more than
  /// the answer, as a login shell's logout files may print after it.
  package static let outputLinesKept = 100

  package static func editor(fromOutput output: String) -> Found? {
    let lines = output.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    guard let start = lines.lastIndex(of: marker) else { return nil }
    let answer = lines[(start + 1)...]
    if let named = answer.prefix(2).lazy
      .map({ $0.trimmingCharacters(in: .whitespaces) }).first(where: { !$0.isEmpty })
    {
      return .named(named)
    }
    // A function prints its bare name and an alias its definition: only a path is a program.
    let installed = Set(
      answer.dropFirst(2).filter { $0.hasPrefix("/") }
        .compactMap { $0.split(separator: "/").last.map(String.init) })
    return installable.first { installed.contains($0) }.map { .installed($0) }
  }
}
