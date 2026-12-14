import ErwinCore
import ErwinProtocol

@testable import ErwinServer

extension WindowManager {
  /// What `erwin window list` would show; empty when it answers with an error.
  package var listed: [WindowInfo] {
    guard case .windows(let windows) = windows() else { return [] }
    return windows
  }
}
