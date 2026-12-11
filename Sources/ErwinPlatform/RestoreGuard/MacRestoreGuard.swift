import ErwinRuntime
import ErwinServer
import Foundation

/// The mark is an empty file at `markerPath`, there while a start applies the state file at
/// `statePath`.
@MainActor
package final class MacRestoreGuard: RestoreGuard {
  private static let log = ErwinLog(category: "manager")
  private let markerPath: String
  private let statePath: String

  package init(markerPath: String, statePath: String) {
    self.markerPath = markerPath
    self.statePath = statePath
  }

  /// Whether the last start died while it applied the state file. If so, the file is removed
  /// and so is the mark; a file that can't be removed keeps the mark, so the next start doesn't
  /// read it either.
  package func dropStateIfInterrupted() -> Bool {
    guard isMarked else { return false }
    do {
      if FileManager.default.fileExists(atPath: statePath) {
        try FileManager.default.removeItem(atPath: statePath)
      }
    } catch {
      Self.log.warning(
        "state removing failed - \(statePath) - \(error.localizedDescription); "
          + "it stays unread while \(markerPath) is there")
      return true
    }
    restoreFinished()
    return true
  }

  package func restoreStarting() {
    if !FileManager.default.createFile(atPath: markerPath, contents: Data()) {
      Self.log.warning(
        "restore marking failed - \(markerPath) - a crash while restoring won't be noticed")
    }
  }

  package func restoreFinished() {
    guard isMarked else { return }
    do {
      try FileManager.default.removeItem(atPath: markerPath)
    } catch {
      Self.log.warning(
        "restore unmarking failed - \(markerPath) - \(error.localizedDescription); "
          + "the next start will drop the state file")
    }
  }

  private var isMarked: Bool { FileManager.default.fileExists(atPath: markerPath) }
}
