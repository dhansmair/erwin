import Foundation

/// A `Erwin.app` that `erwin start` launches through LaunchServices, so erwind is responsible
/// for itself and holds its own Accessibility grant instead of the terminal's.
package struct AppLaunch: Equatable, Sendable {
  /// What an erwind spawned from the terminal inherited and still needs: where its config is,
  /// and what `config edit` runs.
  private static let passedVariables = ["ERWIN_CONFIG", "PATH", "EDITOR", "VISUAL"]

  /// Where `make` or Homebrew put the app, next to `erwin`.
  package let path: String
  /// Where a release runs from: a copy of `path` in `~/Applications`, where Spotlight finds it
  /// (not in a hidden folder, nor under Homebrew's).
  package let installedPath: String
  /// Passed with `open --env`: LaunchServices doesn't hand the terminal's environment on.
  package let environment: [String: String]

  package var executablePath: String { Self.executable(in: path) }

  package init(path: String, installedPath: String, environment: [String: String]) {
    self.path = path
    self.installedPath = installedPath
    self.environment = environment
  }

  package static func executable(in app: String) -> String { app + "/Contents/MacOS/erwind" }

  /// The `Erwin.app` in the same folder as the `erwin` binary at `client`, after resolving
  /// symlinks, told the socket `erwin` uses. LaunchServices starts the app in `/`, so relative
  /// paths are made absolute against `workingDirectory`, where `erwin` runs.
  package static func nextTo(
    _ client: URL, home: String, socketPath: String, environment: [String: String],
    workingDirectory: String
  ) -> AppLaunch {
    let path = client.resolvingSymlinksInPath().deletingLastPathComponent()
      .appendingPathComponent("Erwin.app").path
    var passed = environment.filter { passedVariables.contains($0.key) && !$0.value.isEmpty }
    passed["ERWIN_SOCKET"] = socketPath
    for name in ["ERWIN_SOCKET", "ERWIN_CONFIG"] {
      guard let value = passed[name], !value.hasPrefix("/") else { continue }
      passed[name] =
        URL(
          fileURLWithPath: value,
          relativeTo: URL(fileURLWithPath: workingDirectory, isDirectory: true)
        )
        .standardizedFileURL.path
    }
    // Resolved as erwind resolves its own path, so the two compare equal.
    let installed = URL(fileURLWithPath: home + "/Applications/Erwin.app")
      .resolvingSymlinksInPath().path
    return AppLaunch(path: path, installedPath: installed, environment: passed)
  }
}
