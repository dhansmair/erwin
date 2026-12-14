import CoreGraphics
import ErwinClient
import ErwinProtocol
import ErwinRuntime
import Foundation

func fail(_ message: String, code: Int32) -> Never {
  FileHandle.standardError.write(Data((message + "\n").utf8))
  exit(code)
}

let invocation: Invocation
do {
  invocation = try CommandLineParser.parse(Array(CommandLine.arguments.dropFirst()))
} catch CommandLineError.usage(let message) {
  fail("erwin: \(message)\n\n\(CommandLineParser.usage)", code: 2)
} catch {
  fail("erwin: \(error)", code: 2)
}

/// A failure from a hotkey prints nowhere, so it is posted as a notification (`FailureReport`).
func report(_ outcome: FailureReport.Outcome, of command: FailureReport.Command) {
  let text = CommandLine.arguments.dropFirst().joined(separator: " ")
  let isTerminal = isatty(STDERR_FILENO) == 1
  carryOut(FailureReport.choose(after: outcome, of: command, text: text, isTerminal: isTerminal))
}

func carryOut(_ report: FailureReport) {
  do {
    switch report {
    case .none: break
    case .byServer(let request, let fallback):
      // Whatever kept erwind from posting it (not running, no notifier, an older build), the
      // notice is posted here instead.
      let answer = try? IPCClient().send(request)
      if answer != .ok { carryOut(fallback) }
    case .here(let title, let body):
      try DesktopNotice.post(title: title, body: body, stampPath: Paths.noticeStampPath())
    }
  } catch {
    FileHandle.standardError.write(Data("erwin: notice posting failed: \(error)\n".utf8))
  }
}

func show(_ response: Response, of command: FailureReport.Command) {
  let (text, success) = ResponseFormatter.format(response, as: invocation.format)
  if success {
    FileHandle.standardOutput.write(Data((text + "\n").utf8))
  } else {
    report(.answered(response), of: command)
    fail("erwin: \(text)", code: 1)
  }
}

func answer(to request: Request) -> Response {
  do {
    return try IPCClient().send(request)
  } catch IPCClientError.serverNotRunning(let path) {
    report(.serverNotRunning, of: .request(request))
    fail(
      "erwin: erwind is not running (no server at \(path)); start it with `erwin start`", code: 1)
  } catch {
    report(.failed("\(error)"), of: .request(request))
    fail("erwin: \(error)", code: 1)
  }
}

func send(_ request: Request) {
  show(answer(to: request), of: .request(request))
}

/// On stderr, so that a pipe gets only the log.
func setLogLevel(_ level: LogLevel) {
  let request = Request.configSet(name: "log.level", value: level.rawValue)
  let (text, success) = ResponseFormatter.format(answer(to: request), as: .text)
  guard success else { fail("erwin: \(text)", code: 1) }
  let note =
    "erwin: log.level is \(level.rawValue) until erwind reads the config file again or stops\n"
  FileHandle.standardError.write(Data(note.utf8))
}

/// Edits erwind's config file here; without erwind, the file it would read.
func editInTerminal(with editor: String) {
  var status: ServerStatus?
  do {
    if case .status(let answer) = try IPCClient().send(.status) { status = answer }
  } catch IPCClientError.serverNotRunning {
    // Nothing to reload then, and the file is still worth editing.
  } catch {
    fail("erwin: \(error)", code: 1)
  }
  let path = status?.configPath ?? Paths.configPath()
  let before = FileManager.default.contents(atPath: path)
  do {
    try TerminalEditor.edit(path, with: editor)
  } catch {
    fail("erwin: \(error)", code: 1)
  }
  // erwind applied each save already; reloading once more prints what it made of the file. An
  // edit left unsaved keeps what `config set` changed.
  if status != nil, FileManager.default.contents(atPath: path) != before { send(.reload) }
}

switch invocation.action {
case .send(var request):
  // `debug at` without a point asks about the pointer, which only this side can read.
  if case .debugAt(nil) = request { request = .debugAt(CGEvent(source: nil)?.location) }
  send(request)
case .editConfig:
  let isTerminal = isatty(STDIN_FILENO) == 1 && isatty(STDOUT_FILENO) == 1
  let environment = ProcessInfo.processInfo.environment
  switch ConfigEditing.choose(isTerminal: isTerminal, environment: environment) {
  case .inTerminal(let editor): editInTerminal(with: editor)
  case .byServer: send(.configEdit)
  }
case .showLog(let level):
  if let level { setLogLevel(level) }
  do {
    try LogViewer.show(Paths.logPath(), isTerminal: isatty(STDOUT_FILENO) == 1)
  } catch {
    fail("erwin: \(error)", code: 1)
  }
case .printVersion:
  FileHandle.standardOutput.write(Data("erwin \(ErwinVersion.current)\n".utf8))
case .daemon(let command):
  guard let client = Bundle.main.executableURL else {
    fail("erwin: cannot find its own executable, so it doesn't know where erwind is", code: 1)
  }
  let controller = DaemonController(
    system: ProcessDaemonSystem(),
    serverPath: DaemonController.serverPath(nextTo: client),
    logPath: Paths.logPath(),
    app: AppLaunch.nextTo(
      client, home: NSHomeDirectory(), socketPath: Paths.socketPath(),
      environment: ProcessInfo.processInfo.environment,
      workingDirectory: FileManager.default.currentDirectoryPath))
  show(controller.run(command), of: .daemon(command))
}
