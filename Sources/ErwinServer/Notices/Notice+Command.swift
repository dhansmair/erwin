extension Notice {
  static let commandKey = "command"

  /// A command failed where nobody saw its error: from a hotkey, not a terminal.
  package static func commandFailed(_ command: String, error: String) -> Notice {
    Notice(
      key: commandKey, title: "Command failed: erwin \(command)", body: error, opening: .log)
  }
}
