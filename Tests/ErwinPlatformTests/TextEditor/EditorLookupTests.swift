import Testing

@testable import ErwinPlatform

@Suite("EditorLookup")
struct EditorLookupTests {
  private static let marker = EditorLookup.marker

  @Test(arguments: [
    // VISUAL wins over EDITOR, and either over an editor found installed.
    (["code --wait", "nvim", "/opt/homebrew/bin/hx"], "code --wait"),
    (["", "nvim", "/opt/homebrew/bin/hx"], "nvim"),
    ([" ", "", "/opt/homebrew/bin/hx"], "hx"),
    // In the order of `EditorLookup.installable`, not the order the shell printed them.
    (["", "", "/usr/local/bin/micro", "/opt/homebrew/bin/nvim"], "nvim"),
    (["", "", "/opt/homebrew/bin/emacs"], "emacs"),
  ])
  func theEditorIsTheFirstOfVisualEditorAndAnInstalledOne(lines: [String], editor: String) {
    #expect(EditorLookup.editor(fromOutput: output(lines)) == editor)
  }

  /// vim, vi and nano come with macOS, so having them says nothing about what the user uses.
  @Test func anEditorMacOSShipsIsNotTaken() {
    #expect(
      EditorLookup.editor(fromOutput: output(["", "", "/usr/bin/vim", "/usr/bin/nano"])) == nil)
  }

  @Test func whatStartupFilesPrintBeforeTheAnswerIsSkipped() {
    let printed = "Welcome!\n/usr/bin/nvim\n" + output(["", ""])
    #expect(EditorLookup.editor(fromOutput: printed) == nil)
  }

  @Test(arguments: ["", "no marker\n"])
  func withoutAnAnswerThereIsNoEditor(printed: String) {
    #expect(EditorLookup.editor(fromOutput: printed) == nil)
  }

  @Test func theQueryAsksForEveryInstallableEditor() {
    for name in EditorLookup.installable {
      #expect(EditorLookup.query.contains(" " + name))
    }
  }

  private func output(_ lines: [String]) -> String {
    ([Self.marker] + lines).joined(separator: "\n") + "\n"
  }
}
