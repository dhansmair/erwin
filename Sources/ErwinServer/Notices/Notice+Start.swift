extension Notice {
  package static let startKey = "start"

  /// What the start took over from the state file.
  package static func start(_ message: String) -> Notice {
    Notice(key: startKey, title: "erwin started", body: message, opening: .log)
  }
}
