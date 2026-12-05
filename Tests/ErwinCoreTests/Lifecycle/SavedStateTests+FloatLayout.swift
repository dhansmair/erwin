import CoreGraphics
import Foundation
import Testing

@testable import ErwinCore

/// A workspace in the float layout through the saved state: workspace 1 holds windows 1 and 2,
/// window 1 remembered where it was when the workspace left the screen.
@Suite("Saved state: the float layout")
struct SavedStateFloatLayoutTests {
  private let floatedAt = CGRect(x: 100, y: 100, width: 300, height: 200)
  private let display = DisplayKey("display")

  private func saved() -> SavedState {
    var rows = DisplayRows(keys: [display], configured: [[1, 2]], newLayout: .float)
    rows[0][0].sync(eligible: ids(1, 2))
    rows[0][0].rememberFloatingFrames([Placement(id: WindowID(1), frame: floatedAt)])
    return SavedState(rows: rows, floated: [], tilingEnabled: true, originalFrames: [:])
  }

  @Test func itsWindowsComeBackUnflaggedAndWhereTheyWere() throws {
    let path = NSTemporaryDirectory() + "erwin-state-\(UUID().uuidString)/erwin.state.json"
    defer { try? FileManager.default.removeItem(atPath: path) }
    try saved().write(to: path)
    let read = try #require(try SavedState.read(from: path))
    let restored = read.rows(count: 2) { _ in true }[0][0]
    #expect(restored.layout == .float)
    #expect(restored.windows == ids(1, 2))
    #expect(restored.floating.isEmpty)
    #expect(restored.floatingFrame(of: WindowID(1)) == floatedAt)
    #expect(restored.floatingFrame(of: WindowID(2)) == nil)
  }

  @Test func aWindowWhoseAppIsHiddenKeepsWhereItWas() {
    var rows = DisplayRows(keys: [display], configured: [[1, 2]], newLayout: .float)
    rows[0][0].sync(eligible: ids(1, 2))
    rows[0][0].rememberFloatingFrames([Placement(id: WindowID(1), frame: floatedAt)])
    rows[0][0].hide(WindowID(1))
    let state = SavedState(rows: rows, floated: [], tilingEnabled: true, originalFrames: [:])
    let restored = state.rows(count: 2) { _ in true }[0][0]
    #expect(restored.hidden == ids(1))
    #expect(restored.floatingFrame(of: WindowID(1)) == floatedAt)
  }

  @Test func aFileFromBeforeTheFloatLayoutHasNoFloatingWindows() throws {
    var state = saved()
    state.displays?[0].workspaces[0].floatingWindows = nil
    let restored = state.rows(count: 2) { _ in true }[0][0]
    #expect(restored.windows == ids(1, 2))
    #expect(restored.floatingFrame(of: WindowID(1)) == nil)
  }

  @Test func aLateWindowComesBackWhereItWas() {
    var late = LateHandOver(saved(), taken: [WindowID(2)])
    var rows = DisplayRows(keys: [display], configured: [[1, 2]], newLayout: .float)
    rows[0][0].sync(eligible: ids(2))
    var floated: Set<WindowID> = []
    let window = WindowInfo(
      id: WindowID(1), processID: 1, appName: "App", title: "", frame: floatedAt, kind: .standard,
      isMinimized: false, isFullscreen: false, isFocused: false)
    late.restore([window], into: &rows, floated: &floated)
    #expect(rows[0][0].windows == ids(1, 2))
    #expect(rows[0][0].floatingFrame(of: WindowID(1)) == floatedAt)
  }
}
