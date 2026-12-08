/// Telling the user about a failure they would otherwise not see.
extension WindowManager {
  /// Posts `notice` unless the config turns notifications off or the same kind was just posted.
  func notify(_ notice: Notice) {
    notices.post(notice, isEnabled: config.notifications.enabled)
  }

  /// The failure of kind `key` is over: its notice is taken away, and the next one goes out.
  func withdrawNotice(_ key: String) {
    notices.withdraw(key)
  }
}
