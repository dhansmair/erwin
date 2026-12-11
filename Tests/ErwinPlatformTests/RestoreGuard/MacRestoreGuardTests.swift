import Foundation
import Testing

@testable import ErwinPlatform

@Suite("Mac restore guard")
@MainActor
struct MacRestoreGuardTests {
  @Test func theMarkIsThereOnlyWhileRestoring() {
    let path = NSTemporaryDirectory() + "erwin-restoring-\(UUID().uuidString)"
    defer { try? FileManager.default.removeItem(atPath: path) }
    let restoreGuard = MacRestoreGuard(path: path)
    #expect(!restoreGuard.wasInterrupted)
    restoreGuard.restoreStarting()
    #expect(MacRestoreGuard(path: path).wasInterrupted, "a start dying here leaves the mark")
    restoreGuard.restoreFinished()
    #expect(!restoreGuard.wasInterrupted)
  }
}
