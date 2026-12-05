import AppKit
import ErwinConfig
import ErwinRuntime
import UniformTypeIdentifiers

/// Opens a file in the user's editor: `command` if it is set, else as `EditorLaunch` chooses.
/// Not unit tested; keep it thin.
package enum TextEditor {
  private static let log = ErwinLog(category: "manager")

  /// Writes the sample config first if the file is missing: an editor may refuse a path that
  /// doesn't exist. Returns once the editor is launched, or the login shell asked for it, without
  /// waiting for either.
  @MainActor
  package static func open(_ path: String, command: String) throws {
    _ = try SampleConfig.writeIfMissing(at: path)
    if !command.isEmpty {
      try Process.run(
        URL(fileURLWithPath: "/bin/sh"), arguments: ["-c", command + #" "$1""#, "sh", path])
      return
    }
    let terminals = terminalFacts()
    let environment = ProcessInfo.processInfo.environment
    if let editor = [environment["VISUAL"], environment["EDITOR"]]
      .compactMap({ $0 }).first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty })
    {
      try launch(.choose(editor: editor, terminals: terminals), path: path)
      return
    }
    try askLoginShell { editor in
      do {
        try launch(.choose(editor: editor, terminals: terminals), path: path)
      } catch {
        log.warning("editor launching failed - \(path) - \(error.localizedDescription)")
      }
    }
  }

  private static func launch(_ launch: EditorLaunch, path: String) throws {
    // A script of its own for each launch, which removes itself, so two quick launches can't
    // write one script while the other runs it.
    let scriptURL = FileManager.default.temporaryDirectory
      .appendingPathComponent("erwin/edit-config-\(UUID().uuidString).command")
    let invocation = launch.invocation(
      path: path, shell: shell, scriptPath: scriptURL.path, home: NSHomeDirectory())
    if let script = invocation.script {
      try FileManager.default.createDirectory(
        at: scriptURL.deletingLastPathComponent(), withIntermediateDirectories: true)
      guard
        FileManager.default.createFile(
          atPath: scriptURL.path, contents: Data(script.utf8),
          attributes: [.posixPermissions: 0o755])
      else { throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: scriptURL.path]) }
    }
    log.info("editor launching - \(launch)")
    let process = Process()
    process.executableURL = URL(fileURLWithPath: invocation.arguments[0])
    process.arguments = Array(invocation.arguments.dropFirst())
    process.standardInput = FileHandle.nullDevice
    try process.run()
  }

  /// erwind started at login doesn't have the variables a shell's startup files set. The shell
  /// runs in the background, so a slow one doesn't hold erwind up.
  private static func askLoginShell(then open: @escaping @Sendable (String?) -> Void) throws {
    let process = Process()
    let output = Pipe()
    process.executableURL = URL(fileURLWithPath: "/bin/sh")
    // `tail` keeps only the two lines, whatever the startup files print before them.
    process.arguments = [
      "-c", #""$1" -lic 'echo "$VISUAL"; echo "$EDITOR"' </dev/null 2>/dev/null | tail -n 2"#,
      "sh", shell,
    ]
    process.standardOutput = output
    process.terminationHandler = { _ in
      let data = output.fileHandleForReading.readDataToEndOfFile()
      let lines = (String(bytes: data, encoding: .utf8) ?? "").split(separator: "\n")
      open(lines.map(String.init).first { !$0.trimmingCharacters(in: .whitespaces).isEmpty })
    }
    try process.run()
  }

  private static var shell: String {
    if let shell = ProcessInfo.processInfo.environment["SHELL"], !shell.isEmpty { return shell }
    guard let entry = getpwuid(getuid()), let shell = entry.pointee.pw_shell else {
      return "/bin/zsh"
    }
    return String(cString: shell)
  }

  @MainActor
  private static func terminalFacts() -> TerminalFacts {
    let workspace = NSWorkspace.shared
    let handler = UTType("com.apple.terminal.shell-script")
      .flatMap { workspace.urlForApplication(toOpen: $0) }
      .flatMap { Bundle(url: $0)?.bundleIdentifier }
    return TerminalFacts(
      commandScriptHandler: handler,
      running: Set(workspace.runningApplications.compactMap(\.bundleIdentifier)),
      installed: Set(
        TerminalApp.known.map(\.bundleID).filter {
          workspace.urlForApplication(withBundleIdentifier: $0) != nil
        }))
  }
}
