package enum DaemonError: Error, Equatable, Sendable, CustomStringConvertible {
  /// A server answers, but not to `status`: it was built before `status` existed.
  case outdatedServer
  /// The socket accepts connections, but the server didn't reply in time.
  case unresponsive
  case notRunning
  case missingServer(String)
  /// The `Erwin.app` at this path holds an older `erwind` than the one next to it.
  case staleApp(String)
  case spawnFailed(String)
  case installFailed(String, String)
  case resetFailed(String, String)
  case exitedAtStartup(log: String)
  /// `pid` is `nil` for an app launched through LaunchServices, which doesn't say it.
  case noAnswer(pid: Int32?, logPath: String)
  case cannotSignal(Int32)
  case stillRunning(Int32)
  /// erwind runs (`report` says so) but can't reach the windows.
  case cannotReachWindows(report: String, problem: String)

  package var description: String {
    switch self {
    case .outdatedServer:
      "an erwind from an older build is running, and it can't be stopped from here; stop it with "
        + "`pkill erwind` (or Ctrl-C in its terminal), then run `erwin start`"
    case .unresponsive:
      "erwind is running but did not answer"
    case .notRunning:
      "erwind is not running"
    case .missingServer(let path):
      "cannot find erwind at \(path) (erwin starts the erwind in its own folder)"
    case .staleApp(let path):
      "\(path) is older than the erwind next to it; rebuild it with `make build` (or "
        + "`make install`), or remove it to run that erwind under the terminal's permission"
    case .resetFailed(let bundleID, let reason):
      "cannot reset the Accessibility permission of \(bundleID): \(reason)"
    case .installFailed(let path, let reason):
      "cannot install erwind's app at \(path): \(reason)"
    case .spawnFailed(let reason):
      "cannot start erwind: \(reason)"
    case .exitedAtStartup(let log):
      "erwind exited right after starting" + (log.isEmpty ? "" : ":\n" + log)
    case .noAnswer(let pid, let logPath):
      "erwind\(pid.map { " (pid \($0))" } ?? "") started but did not answer; see \(logPath)"
    case .cannotSignal(let pid):
      "cannot signal erwind (pid \(pid))"
    case .stillRunning(let pid):
      "erwind (pid \(pid)) is still running; it may be stuck putting windows back "
        + "(`kill -9 \(pid)` stops it, but leaves parked windows at the right edge)"
    case .cannotReachWindows(let report, let problem):
      report + "\n" + problem
    }
  }
}
