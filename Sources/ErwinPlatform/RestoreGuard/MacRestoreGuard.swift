import ErwinRuntime
import ErwinServer
import Foundation

/// The mark is an empty file at `path`, there while a start applies the state file.
@MainActor
package final class MacRestoreGuard: RestoreGuard {
  private static let log = ErwinLog(category: "manager")
  private let path: String

  package init(path: String) {
    self.path = path
  }

  /// Whether the last start died while it applied the state file.
  package var wasInterrupted: Bool { FileManager.default.fileExists(atPath: path) }

  package func restoreStarting() {
    if !FileManager.default.createFile(atPath: path, contents: Data()) {
      Self.log.warning(
        "restore marking failed - \(path) - a crash while restoring won't be noticed")
    }
  }

  package func restoreFinished() {
    guard wasInterrupted else { return }
    do {
      try FileManager.default.removeItem(atPath: path)
    } catch {
      Self.log.warning(
        "restore unmarking failed - \(path) - \(error.localizedDescription); "
          + "the next start will drop the state file")
    }
  }
}
