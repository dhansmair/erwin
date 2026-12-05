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
    #expect(invocation(of: launch).arguments == ["/usr/bin/open", "-t", "/h/c/erwin.toml"])
  }

  @Test(arguments: ["code --wait", "/usr/local/bin/zed --wait", "subl -w"])
  func aGraphicalEditorRunsWithoutATerminal(editor: String) {
    let launch = EditorLaunch.choose(
      editor: editor, terminals: TerminalFacts(running: [Self.ghostty]))
    #expect(launch == .direct(editor: editor))
    #expect(
      invocation(of: launch).arguments == ["/bin/zsh", "-lic", editor + " '/h/c/erwin.toml'"])
  }

  /// Quoted into the command, not passed as `$1`, so that fish reads it too.
  @Test func thePathIsQuotedIntoTheCommand() {
    let launch = EditorLaunch.direct(editor: "code --wait")
    #expect(
      invocation(of: launch, path: "/it's here/erwin.toml").arguments == [
        "/bin/zsh", "-lic", #"code --wait '/it'\''s here/erwin.toml'"#,
      ])
  }

  @Test(arguments: [
    // A script handler chosen on purpose wins over a running terminal.
    (TerminalFacts(commandScriptHandler: iTerm, running: [ghostty]), iTerm),
    // An unknown handler is often an editor set to show scripts.
    (TerminalFacts(commandScriptHandler: "com.barebones.bbedit", running: [ghostty]), ghostty),
    // Terminal.app as the handler is only the default.
    (TerminalFacts(commandScriptHandler: terminal, running: [ghostty]), ghostty),
    // A running terminal wins over an installed one, Terminal.app over none.
    (TerminalFacts(running: [terminal], installed: [ghostty]), terminal),
    (TerminalFacts(running: [terminal, ghostty]), ghostty),
    (TerminalFacts(installed: [ghostty]), ghostty),
    (TerminalFacts(commandScriptHandler: terminal), terminal),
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

  @Test func aTerminalThatTakesArgumentsIsGivenTheCommandAndATitle() {
    let launch = EditorLaunch.choose(
      editor: "nvim", terminals: TerminalFacts(running: [Self.ghostty]))
    let invocation = invocation(of: launch)
    #expect(
      invocation.arguments == [
        "/usr/bin/open", "-n", "-b", Self.ghostty, "--args", "--title=nvim ~/c/erwin.toml", "-e",
        "/bin/zsh", "-lic", "exec nvim '/h/c/erwin.toml'",
      ])
    #expect(invocation.script == nil)
  }

  @Test func aTerminalWithoutATitleOptionIsGivenOnlyTheCommand() throws {
    let wezTerm = try #require(Self.known("com.github.wez.wezterm"))
    #expect(
      invocation(of: .inTerminal(wezTerm, editor: "nvim")).arguments == [
        "/usr/bin/open", "-n", "-b", wezTerm.bundleID, "--args", "start", "--",
        "/bin/zsh", "-lic", "exec nvim '/h/c/erwin.toml'",
      ])
  }

  @Test func aTerminalThatOpensScriptsIsGivenATitledScript() {
    let launch = EditorLaunch.choose(editor: "nvim", terminals: TerminalFacts())
    let invocation = invocation(of: launch)
    #expect(invocation.arguments == ["/usr/bin/open", "-b", Self.terminal, "/t/edit.command"])
    #expect(
      invocation.script
        == #"""
        #!/bin/sh
        rm -f -- "$0"
        printf '\033]0;%s\007' 'nvim ~/c/erwin.toml'
        exec '/bin/zsh' '-lic' 'exec nvim '\''/h/c/erwin.toml'\'''

        """#)
  }

  @Test(arguments: [
    ("/h/c/erwin.toml", "nvim ~/c/erwin.toml"),
    ("/hx/erwin.toml", "nvim /hx/erwin.toml"),
  ])
  func theTitleShortensOnlyAPathInTheHomeFolder(path: String, title: String) throws {
    let ghostty = try #require(Self.known(Self.ghostty))
    let arguments = invocation(of: .inTerminal(ghostty, editor: "nvim"), path: path).arguments
    #expect(arguments.contains("--title=" + title))
  }

  private static func known(_ bundleID: String) -> TerminalApp? {
    TerminalApp.known.first { $0.bundleID == bundleID }
  }

  private func invocation(of launch: EditorLaunch, path: String = "/h/c/erwin.toml")
    -> EditorLaunch.Invocation
  {
    launch.invocation(path: path, shell: "/bin/zsh", scriptPath: "/t/edit.command", home: "/h")
  }
}
