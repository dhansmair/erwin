import ApplicationServices
import ErwinCore
import Foundation

@testable import ErwinPlatform

extension FakeAXClient {
  /// Delivers the notification, if it is registered: a window notification on the window's
  /// element, an app notification on the app's. Returns whether it was delivered.
  @MainActor
  @discardableResult
  func post(_ notification: String, for id: UInt32, in app: pid_t) -> Bool {
    let element = Self.windowBase + pid_t(id)
    let isAppNotification = (AXBridge.appNotifications + AXBridge.tabNotifications).contains(
      notification)
    let target = isAppNotification ? app : element
    let handler = lock.withLock { () -> (@MainActor (String, AXUIElement) -> Void)? in
      let registration = Registration(app: app, element: target, notification: notification)
      return state.registered.contains(registration) ? state.handlers[app] : nil
    }
    handler?(notification, AXUIElementCreateApplication(element))
    return handler != nil
  }

  func element(of id: UInt32) -> AXUIElement { Self.element(of: WindowID(id)) }

  func isObserving(_ app: pid_t) -> Bool { lock.withLock { state.handlers[app] != nil } }
}
