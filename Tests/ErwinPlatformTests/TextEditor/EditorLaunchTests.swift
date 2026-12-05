import Testing

@testable import ErwinPlatform

@Suite("EditorLaunch")
struct EditorLaunchTests {
  private static let ghostty = "com.mitchellh.ghostty"
  private static let iTerm = "com.googlecode.iterm2"
  private static let terminal = "com.apple.Terminal"

  @Test(arguments: [nil, "", "  "])
  func withoutAnEditorOpensTheDefaultTextEditor(editor: String?) {
    let launch = EditorLaunch.choose(editor: editor, terminals: TerminalFacts())
    #expect(launch == .defaultTextEditor)
    #expect(invocation(of: launch).arguments == ["/usr/bin/open", "-t", "/c/erwin.toml"])
  }

  @Test(arguments: ["code --wait", "/usr/local/bin/zed --wait", "subl -w"])
  func aGraphicalEditorRunsWithoutATerminal(editor: String) {
    let launch = EditorLaunch.choose(
      editor: editor, terminals: TerminalFacts(running: [Self.ghostty]))
    #expect(launch == .direct(editor: editor))
    #expect(
      invocation(of: launch).arguments == [
        "/bin/zsh", "-lic", editor + #" "$1""#, "erwin", "/c/erwin.toml",
      ])
  }

  @Test(arguments: [
    // A script handler chosen on purpose wins over a running terminal.
    (TerminalFacts(scriptHandler: iTerm, running: [ghostty]), iTerm),
    // Terminal.app as the handler is only the default.
    (TerminalFacts(scriptHandler: terminal, running: [ghostty]), ghostty),
    // A running terminal wins over an installed one, Terminal.app over none.
    (TerminalFacts(running: [terminal], installed: [ghostty]), terminal),
    (TerminalFacts(running: [terminal, ghostty]), ghostty),
    (TerminalFacts(installed: [ghostty]), ghostty),
    (TerminalFacts(scriptHandler: terminal), terminal),
    (TerminalFacts(), terminal),
  ])
  func aTerminalEditorRunsInTheTerminalTheUserPrefers(terminals: TerminalFacts, expected: String) {
    guard
      case .inTerminal(let app, "nvim") = EditorLaunch.choose(editor: "nvim", terminals: terminals)
    else {
      Issue.record("not run in a terminal")
      return
    }
    #expect(app.bundleID == expected)
  }

  @Test func aTerminalThatTakesArgumentsIsGivenTheCommand() {
    let launch = EditorLaunch.choose(
      editor: "nvim", terminals: TerminalFacts(running: [Self.ghostty]))
    let invocation = invocation(of: launch)
    #expect(
      invocation.arguments == [
        "/usr/bin/open", "-n", "-b", Self.ghostty, "--args", "-e",
        "/bin/zsh", "-lic", #"exec nvim "$1""#, "erwin", "/c/erwin.toml",
      ])
    #expect(invocation.script == nil)
  }

  @Test func aTerminalThatOpensScriptsIsGivenAQuotedScript() {
    let launch = EditorLaunch.choose(editor: "nvim", terminals: TerminalFacts())
    let invocation = invocation(of: launch, path: "/it's here/erwin.toml")
    #expect(invocation.arguments == ["/usr/bin/open", "-b", Self.terminal, "/t/edit.command"])
    #expect(
      invocation.script
        == #"""
        #!/bin/sh
        exec '/bin/zsh' '-lic' 'exec nvim "$1"' 'erwin' '/it'\''s here/erwin.toml'

        """#)
  }

  private func invocation(of launch: EditorLaunch, path: String = "/c/erwin.toml")
    -> EditorLaunch.Invocation
  {
    launch.invocation(path: path, shell: "/bin/zsh", scriptPath: "/t/edit.command")
  }
}
