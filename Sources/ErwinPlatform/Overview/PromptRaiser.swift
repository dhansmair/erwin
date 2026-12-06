import AppKit
import ErwinRuntime

/// macOS's prompt for the Screen Recording permission is a window of a background-only agent,
/// which erwind's window tracking doesn't watch. It opens at the normal level without the keys,
/// so whatever is focused after it covers it (`devdocs/macos-behaviour.md`, Window pictures).
/// Making the agent frontmost and raising its window brings it in front, as erwind focuses any
/// window.
@MainActor
final class PromptRaiser: PromptRaising {
  private static let agent = "com.apple.accessibility.universalAccessAuthWarn"
  private static let log = ErwinLog(category: "indicator")

  private let bridge = AXBridge(client: MacAXClient())

  func raisePrompt() -> Bool {
    guard
      let processID = NSRunningApplication.runningApplications(withBundleIdentifier: Self.agent)
        .first?.processIdentifier,
      let window = bridge.listedWindows(of: bridge.applicationElement(processID: processID)).first
    else { return false }
    let status = bridge.raise(window: window.element, in: processID)
    guard status == .success else {
      Self.log.warning("permission prompt raising failed - \(status.rawValue)")
      return false
    }
    return true
  }
}
