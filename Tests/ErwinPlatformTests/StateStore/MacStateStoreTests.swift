import ErwinCore
import Foundation
import Testing

@testable import ErwinPlatform

@Suite("Mac state store")
@MainActor
struct MacStateStoreTests {
  @Test func theStateIsReadBackInTheBootItWasSavedIn() throws {
    let path = NSTemporaryDirectory() + "erwin-state-\(UUID().uuidString).json"
    defer { try? FileManager.default.removeItem(atPath: path) }
    let state = SavedState(
      row: WorkspaceRow(count: 2), floated: [], tilingEnabled: true, originalFrames: [:])
    #expect(MacStateStore(path: path, bootSession: "boot-a").save(state))
    let read = try #require(try SavedState.read(from: path, bootSession: "boot-a"))
    #expect(read.bootSession == "boot-a")
    #expect(read.writtenAt != nil)
    #expect(read.row(count: 2) { _ in true } == WorkspaceRow(count: 2))
  }
}
