import Foundation

package enum Paths {
  /// `$ERWIN_SOCKET` if set and non-empty, otherwise `~/.erwin/erwin.sock`.
  package static func socketPath(
    environment: [String: String] = ProcessInfo.processInfo.environment,
    home: String = NSHomeDirectory()
  ) -> String {
    override("ERWIN_SOCKET", in: environment) ?? home + "/.erwin/erwin.sock"
  }

  /// Where `erwin start` sends the server's output: the socket path with `.log` instead of
  /// `.sock` (`~/.erwin/erwin.log` by default), so separate instances keep separate logs.
  package static func logPath(socketPath: String = socketPath()) -> String {
    base(of: socketPath) + ".log"
  }

  /// Where erwind leaves its workspaces for the next erwind when it restarts: the socket path
  /// with `.state.json` instead of `.sock` (`~/.erwin/erwin.state.json` by default).
  package static func statePath(socketPath: String = socketPath()) -> String {
    base(of: socketPath) + ".state.json"
  }

  /// Where erwind marks that it is applying the state file, so the next erwind knows if one died
  /// doing it: the state file's path with `.restoring` added.
  package static func restoreMarkerPath(socketPath: String = socketPath()) -> String {
    statePath(socketPath: socketPath) + ".restoring"
  }

  /// Where `erwin` remembers the last notification it posted itself, so it doesn't post the same
  /// one again moments later.
  package static func noticeStampPath(socketPath: String = socketPath()) -> String {
    base(of: socketPath) + ".notice"
  }

  /// `$ERWIN_CONFIG` if set and non-empty, otherwise `~/.config/erwin/erwin.toml`.
  package static func configPath(
    environment: [String: String] = ProcessInfo.processInfo.environment,
    home: String = NSHomeDirectory()
  ) -> String {
    override("ERWIN_CONFIG", in: environment) ?? home + "/.config/erwin/erwin.toml"
  }

  /// The variable's value, unless it is unset or empty.
  private static func override(_ name: String, in environment: [String: String]) -> String? {
    environment[name].flatMap { $0.isEmpty ? nil : $0 }
  }

  /// The socket path without its `.sock` extension: the stem the log and state files share.
  private static func base(of socketPath: String) -> String {
    let suffix = ".sock"
    return socketPath.hasSuffix(suffix) ? String(socketPath.dropLast(suffix.count)) : socketPath
  }
}
