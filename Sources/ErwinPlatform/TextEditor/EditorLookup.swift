import Foundation

/// Which editor the user's login shell names, or else which one they installed: erwind started at
/// login doesn't have the variables a shell's startup files set.
package enum EditorLookup {
  /// Terminal editors no one has without installing them. vim, vi and nano come with macOS, so
  /// having them says nothing, and someone who never chose vim would be left in it.
  package static let installable = ["nvim", "hx", "micro", "kak", "emacs"]

  static let marker = "erwin-editor-lookup"

  /// Run by the login shell. Its answer follows the marker, after whatever the startup files print;
  /// `command -v` prints the path of each editor installed.
  package static let query =
    #"echo \#(marker); echo "$VISUAL"; echo "$EDITOR"; command -v "#
    + installable.joined(separator: " ")

  /// The most lines the answer has, so a caller can keep only the end of the output.
  package static let answerLines = 3 + installable.count

  package static func editor(fromOutput output: String) -> String? {
    let lines = output.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    guard let start = lines.lastIndex(of: marker) else { return nil }
    let answer = lines[(start + 1)...]
    let named = answer.prefix(2).first { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    if let named { return named.trimmingCharacters(in: .whitespaces) }
    let installed = Set(
      answer.dropFirst(2).compactMap { $0.split(separator: "/").last.map(String.init) })
    return installable.first { installed.contains($0) }
  }
}
