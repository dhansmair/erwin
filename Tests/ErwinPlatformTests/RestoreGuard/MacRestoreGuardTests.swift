import Foundation
import Testing

@testable import ErwinPlatform

@Suite("Mac restore guard")
@MainActor
struct MacRestoreGuardTests {
  private let directory = NSTemporaryDirectory() + "erwin-restore-\(UUID().uuidString)/"
  private var markerPath: String { directory + "erwin.state.json.restoring" }
  private var statePath: String { directory + "erwin.state.json" }

  private func makeGuard() throws -> MacRestoreGuard {
    try FileManager.default.createDirectory(
      atPath: directory, withIntermediateDirectories: true)
    FileManager.default.createFile(atPath: statePath, contents: Data("{}".utf8))
    return MacRestoreGuard(markerPath: markerPath, statePath: statePath)
  }

  @Test func aRestoreThatFinishedKeepsTheStateFile() throws {
    defer { try? FileManager.default.removeItem(atPath: directory) }
    let restoreGuard = try makeGuard()
    restoreGuard.restoreStarting()
    restoreGuard.restoreFinished()
    #expect(!restoreGuard.dropStateIfInterrupted())
    #expect(FileManager.default.fileExists(atPath: statePath))
  }

  @Test func aStartThatDiedRestoringHasItsStateFileDropped() throws {
    defer { try? FileManager.default.removeItem(atPath: directory) }
    try makeGuard().restoreStarting()
    let next = MacRestoreGuard(markerPath: markerPath, statePath: statePath)
    #expect(next.dropStateIfInterrupted())
    #expect(!FileManager.default.fileExists(atPath: statePath))
    #expect(!next.dropStateIfInterrupted(), "the start after it reads the next file again")
  }

  @Test func aStateFileThatCanNotBeRemovedStaysUnread() throws {
    defer {
      try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: directory)
      try? FileManager.default.removeItem(atPath: directory)
    }
    try makeGuard().restoreStarting()
    try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: directory)
    let next = MacRestoreGuard(markerPath: markerPath, statePath: statePath)
    #expect(next.dropStateIfInterrupted())
    #expect(next.dropStateIfInterrupted(), "the mark stays, so the next start doesn't read it")
  }
}
