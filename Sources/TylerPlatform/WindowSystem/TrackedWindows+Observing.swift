import ApplicationServices
import TylerCore

extension TrackedWindows {
  /// Starts tracking the window and observing its notifications, however it was first seen.
  /// Returns the notifications that couldn't be registered, for the caller to log once it can
  /// name the window.
  @MainActor
  mutating func track(
    _ window: AXUIElement, as windowID: WindowID, ownedBy processID: pid_t,
    observingWith bridge: AXBridge
  ) -> [AXBridge.ObservingFailure] {
    track(window, as: windowID, ownedBy: processID)
    return bridge.observe(window: window, processID: processID)
  }
}
