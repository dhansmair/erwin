extension Notice {
  /// The last start stopped while it applied the state file, so this one dropped the file.
  package static let restoreInterrupted = Notice(
    key: "restore", title: "Workspaces not restored",
    body: "erwin stopped while restoring them last time, so it started afresh.", opening: .log)
}
