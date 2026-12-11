import ErwinCore
import ErwinRuntime
import ErwinServer
import Foundation

/// The state file at `path`, stamped with when it was written and in which boot.
@MainActor
package final class MacStateStore: StateStore {
  private static let log = ErwinLog(category: "manager")
  private let path: String
  private let bootSession: String?

  package init(path: String, bootSession: String?) {
    self.path = path
    self.bootSession = bootSession
  }

  package func save(_ state: SavedState) -> Bool {
    var stamped = state
    stamped.writtenAt = Date()
    stamped.bootSession = bootSession
    do {
      try stamped.write(to: path)
      return true
    } catch {
      Self.log.warning(
        "state saving failed - \(error); the next start will tile the windows afresh")
      return false
    }
  }
}
