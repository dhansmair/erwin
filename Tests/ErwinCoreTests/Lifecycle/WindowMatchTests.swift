import CoreGraphics
import Testing

@testable import ErwinCore

@Suite("Window match")
struct WindowMatchTests {
  private func window(_ id: UInt32, app: String?, kind: WindowKind = .standard) -> WindowInfo {
    WindowInfo(
      id: WindowID(id), processID: 1, appName: "App", bundleID: app,
      frame: CGRect(x: 0, y: 0, width: 100, height: 100), kind: kind)
  }

  /// Saved windows 1...n on one workspace, each of the app at the same index of `apps`.
  private func saved(apps: [String?]) -> SavedState {
    var row = WorkspaceRow(count: 1)
    for index in apps.indices { row[0].insert(WindowID(UInt32(index + 1))) }
    var state = SavedState(row: row, floated: [], tilingEnabled: true, originalFrames: [:])
    state.apps = apps.enumerated().map {
      SavedState.WindowApp(id: WindowID(UInt32($0.offset + 1)), processID: 7, bundleID: $0.element)
    }
    return state
  }

  @Test func anAppWithOneWindowOnEachSideIsMatched() {
    let matches = WindowMatch.byApp(
      saved: saved(apps: ["a", "b"]),
      current: [window(40, app: "b"), window(30, app: "a")])
    #expect(matches == [WindowID(1): WindowID(30), WindowID(2): WindowID(40)])
  }

  @Test func anAppWithSeveralSavedWindowsIsLeftOut() {
    let matches = WindowMatch.byApp(
      saved: saved(apps: ["a", "a", "b"]),
      current: [window(30, app: "a"), window(40, app: "b")])
    #expect(matches == [WindowID(3): WindowID(40)])
  }

  @Test func anAppWithSeveralCurrentWindowsIsLeftOut() {
    let matches = WindowMatch.byApp(
      saved: saved(apps: ["a"]), current: [window(30, app: "a"), window(31, app: "a")])
    #expect(matches.isEmpty)
  }

  @Test func windowsWithoutAnAppOrOfAnotherKindDontCount() {
    let matches = WindowMatch.byApp(
      saved: saved(apps: ["a", nil]),
      current: [window(30, app: "a", kind: .dialog), window(31, app: nil), window(32, app: "a")])
    #expect(matches == [WindowID(1): WindowID(32)])
  }

  @Test func aSavedWindowOfAnAppNotRunningStaysUnmatched() {
    #expect(WindowMatch.byApp(saved: saved(apps: ["a"]), current: [window(30, app: "b")]).isEmpty)
  }

  @Test func theOneWindowOfAnAppWithNoWindowNowIsWaitedFor() {
    let waiting = WindowMatch.waitingByApp(
      saved: saved(apps: ["a", "b"]), current: [window(30, app: "b")])
    #expect(waiting == [WindowID(1): "a"])
  }

  @Test func anAppWithSeveralSavedWindowsOrAWindowNowIsNotWaitedFor() {
    let waiting = WindowMatch.waitingByApp(
      saved: saved(apps: ["a", "a", "b", nil]), current: [window(30, app: "b", kind: .dialog)])
    #expect(waiting == [WindowID(3): "b"], "a dialog of the app isn't a window of it")
    #expect(
      WindowMatch.waitingByApp(
        saved: saved(apps: ["a"]), current: [window(30, app: "a"), window(31, app: "a")]
      ).isEmpty)
  }
}
