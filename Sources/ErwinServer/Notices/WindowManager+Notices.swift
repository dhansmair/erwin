/// Telling the user what they would otherwise not see: a failure, or what a start took over.
extension WindowManager {
  /// Posts `notice` unless the config turns notifications off or the same kind was just posted.
  func notify(_ notice: Notice) {
    notices.post(notice, isEnabled: config.notifications.enabled)
  }

  /// A command failed where nobody saw its error; the log says what failed, since a click on the
  /// notice opens it. Returns whether the notice was dealt with (see `NoticePoster.post`).
  func notifyCommandFailed(_ command: String, error: String) -> Bool {
    log.warning("command failed - erwin \(command) - \(error) - run without a terminal")
    return notices.post(
      .commandFailed(command, error: error), isEnabled: config.notifications.enabled)
  }

  /// What notice `key` said is over: the notice is taken away, and the next one goes out.
  func withdrawNotice(_ key: String) {
    notices.withdraw(key)
  }
}
