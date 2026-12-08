/// Posts failure notices to the user. The real one is macOS's Notification Center, through the
/// app erwind runs in (`ErwinPlatform.MacNotifier`); tests use a fake.
@MainActor
package protocol Notifier: AnyObject {
  func post(_ notice: Notice)
  /// Takes away the notice of kind `key` still shown: the failure is over.
  func withdraw(_ key: String)
}
