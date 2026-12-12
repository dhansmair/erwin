/// Telling the user what they would otherwise not see: a failure, or what a start took over.
extension WindowManager {
  /// Posts `notice` unless the config turns notifications off or the same kind was just posted.
  func notify(_ notice: Notice) {
    notices.post(notice, isEnabled: config.notifications.enabled)
  }

  /// What notice `key` said is over: the notice is taken away, and the next one goes out.
  func withdrawNotice(_ key: String) {
    notices.withdraw(key)
  }
}
