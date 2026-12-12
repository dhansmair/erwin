extension Notice {
  /// The last start stopped while it applied the state file, so this one dropped the file.
  package static let restoreInterrupted = Notice(
    key: "restore", title: "Workspaces not restored",
    body: "erwin stopped while restoring them last time, so it started afresh.", opening: .log)
}

extension Notice {
  package static let startKey = "start"

  /// What the start took over from the state file.
  package static func start(_ message: String) -> Notice {
    Notice(key: startKey, title: "erwin started", body: message, opening: .log)
  }
}
