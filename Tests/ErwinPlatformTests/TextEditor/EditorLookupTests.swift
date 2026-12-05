import Testing

@testable import ErwinPlatform

@Suite("EditorLookup")
struct EditorLookupTests {
  private static let marker = EditorLookup.marker

  @Test(arguments: [
    // VISUAL wins over EDITOR, and either over an editor found installed.
    (["code --wait", "nvim", "/opt/homebrew/bin/hx"], EditorLookup.Found.named("code --wait")),
    (["", "nvim", "/opt/homebrew/bin/hx"], .named("nvim")),
    ([" ", "", "/opt/homebrew/bin/hx"], .installed("hx")),
    // In the order of `EditorLookup.installable`, not the order the shell printed them.
    (["", "", "/usr/local/bin/micro", "/opt/homebrew/bin/nvim"], .installed("nvim")),
  ])
  func theEditorIsTheFirstOfVisualEditorAndAnInstalledOne(
    lines: [String], found: EditorLookup.Found
  ) {
    #expect(EditorLookup.editor(fromOutput: output(lines)) == found)
  }

  /// vim, vi and nano come with macOS, so having them says nothing about what the user uses; the
  /// `emacs` of the Emacs.app cask opens a window of its own, leaving the terminal empty.
  @Test(arguments: ["/usr/bin/vim", "/usr/bin/nano", "/opt/homebrew/bin/emacs"])
  func anEditorThatSaysNothingIsNotTaken(path: String) {
    #expect(EditorLookup.editor(fromOutput: output(["", "", path])) == nil)
  }

  /// `command -v` prints a function's bare name, and an alias's definition: neither is a program.
  @Test(arguments: ["nvim", "alias hx='/opt/hx/bin/hx'", "hx: aliased to /opt/hx/bin/hx"])
  func onlyAPathIsAnInstalledEditor(line: String) {
    #expect(EditorLookup.editor(fromOutput: output(["", "", line])) == nil)
  }

  @Test func whatStartupFilesPrintAroundTheAnswerIsSkipped() {
    let printed =
      "Welcome!\n/usr/bin/nvim\n" + output(["", "nvim"]) + "Goodbye from /etc/zlogout\n"
    #expect(EditorLookup.editor(fromOutput: printed) == .named("nvim"))
  }

  @Test(arguments: ["", "no marker\n"])
  func withoutAnAnswerThereIsNoEditor(printed: String) {
    #expect(EditorLookup.editor(fromOutput: printed) == nil)
  }

  /// One name for each `command -v`: POSIX defines it for one, and fish takes one.
  @Test func theQueryAsksForEachInstallableEditorOnItsOwn() {
    for name in EditorLookup.installable {
      #expect(EditorLookup.query.contains("command -v \(name);"))
    }
  }

  private func output(_ lines: [String]) -> String {
    ([Self.marker] + lines).joined(separator: "\n") + "\n"
  }
}
