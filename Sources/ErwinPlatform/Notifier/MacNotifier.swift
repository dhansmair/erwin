import ErwinRuntime
import ErwinServer
import Foundation
import UserNotifications

/// The real `Notifier`: macOS's Notification Center. It needs an app: in a bare erwind,
/// `UNUserNotificationCenter.current()` raises an exception, so erwind makes one only in
/// Erwin.app. macOS asks for the permission at the first notice. Not unit tested; keep it thin.
@MainActor
package final class MacNotifier: NSObject, Notifier {
  private static let log = ErwinLog(category: "manager")
  private nonisolated static let openingKey = "opening"

  private let center = UNUserNotificationCenter.current()
  private let open: @MainActor (Notice.Opening) -> Void
  /// The notice being posted, so posts reach the center in the order they were made.
  private var posting: Task<Void, Never>?

  /// `open` carries out a click on a notice.
  package init(open: @escaping @MainActor (Notice.Opening) -> Void) {
    self.open = open
    super.init()
    center.delegate = self
  }

  package func post(_ notice: Notice) {
    let content = UNMutableNotificationContent()
    content.title = "erwin"
    content.subtitle = notice.title
    content.body = notice.body
    content.userInfo = [Self.openingKey: notice.opening == .config ? "config" : "log"]
    // The key as identifier: a notice replaces the one of its kind still shown.
    let request = UNNotificationRequest(identifier: notice.key, content: content, trigger: nil)
    let previous = posting
    posting = Task { [center] in
      await previous?.value
      do {
        guard try await center.requestAuthorization(options: [.alert]) else {
          Self.log.info("notice skipped - \(notice.key) - notifications aren't allowed")
          return
        }
        try await center.add(request)
      } catch UNError.notificationsNotAllowed {
        // How macOS answers once the user turned them off, or closed its prompt (measured).
        Self.log.info("notice skipped - \(notice.key) - notifications aren't allowed")
      } catch {
        Self.log.warning("notice posting failed - \(notice.key) - \(error.localizedDescription)")
      }
    }
  }

  package func withdraw(_ key: String) {
    center.removeDeliveredNotifications(withIdentifiers: [key])
  }
}

extension MacNotifier: UNUserNotificationCenterDelegate {
  package nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
  ) async {
    let opening = response.notification.request.content.userInfo[Self.openingKey] as? String
    await open(opening == "config" ? .config : .log)
  }

  /// erwind is frontmost while its overview or menu is open, and macOS shows nothing of the
  /// frontmost app's own without this.
  package nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification
  ) async -> UNNotificationPresentationOptions {
    [.banner, .list]
  }
}
