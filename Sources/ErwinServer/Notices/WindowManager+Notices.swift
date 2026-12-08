/// Telling the user about a failure they would otherwise not see.
extension WindowManager {
  /// Posts `notice` unless the config turns notifications off or the same kind was just posted.
  package func notify(_ notice: Notice) {
    notices.post(notice, isEnabled: config.notifications.enabled)
  }
}
