import CoreGraphics
import Testing

@testable import ErwinCore

extension LateHandOverTests {
  @Suite("LateHandOver by app")
  struct ByApp {
    /// Windows 1 (app a), 2 (app b) and 3 (app c) on workspace 1, 4 (app d, focused) on
    /// workspace 2, written in another boot.
    private func saved() -> SavedState {
      var row = WorkspaceRow(count: 2)
      row[0].sync(eligible: [WindowID(1), WindowID(2), WindowID(3)])
      row[1].sync(eligible: [WindowID(4)])
      row[1].setFocus(WindowID(4))
      var state = SavedState(row: row, floated: [], tilingEnabled: true, originalFrames: [:])
      state.apps = ["a", "b", "c", "d"].enumerated().map {
        SavedState.WindowApp(
          id: WindowID(UInt32($0.offset + 1)), processID: 1, bundleID: $0.element)
      }
      return state
    }

    private func window(_ id: UInt32, app: String) -> WindowInfo {
      WindowInfo(
        id: WindowID(id), processID: 9, appName: "App", bundleID: app,
        frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    }

    /// Window 2 (app b) matched to 22; the apps a and d are waited for.
    private func start() -> (DisplayRows, LateHandOver) {
      let state = saved()
      let matches = [WindowID(2): WindowID(22)]
      let waiting = [WindowID(1): "a", WindowID(4): "d"]
      let rows = state.carriedOver(by: matches).rows(count: 2) { $0 == WindowID(22) }
      return (rows, LateHandOver(state, carriedOver: matches, waiting: waiting))
    }

    @Test func aWindowOfTheAppTakesItsPlaceUnderItsNewID() {
      var (rows, late) = start()
      var floated: Set<WindowID> = []
      let outcome = late.restore(
        [window(22, app: "b"), window(31, app: "a")], into: &rows, floated: &floated)
      #expect(outcome.restored == [WindowID(31)])
      #expect(
        rows[0][0].windows == [WindowID(31), WindowID(22)], "before the window that followed")
      #expect(late.count == 1)
    }

    @Test func theSlotGoesToTheFirstWindowOnly() {
      var (rows, late) = start()
      var floated: Set<WindowID> = []
      late.restore(
        [window(31, app: "a"), window(32, app: "a")], into: &rows, floated: &floated)
      #expect(rows[0][0].windows == [WindowID(31), WindowID(22)])
      #expect(rows.location(holding: WindowID(32)) == nil)
    }

    @Test func aWindowOfAnotherAppDoesntTakeASlot() {
      var (rows, late) = start()
      var floated: Set<WindowID> = []
      late.restore([window(31, app: "z")], into: &rows, floated: &floated)
      #expect(late.count == 2)
      #expect(rows.location(holding: WindowID(31)) == nil)
    }

    @Test func aWindowKeepsItsFocusAndWorkspace() {
      var (rows, late) = start()
      var floated: Set<WindowID> = []
      late.restore([window(41, app: "d")], into: &rows, floated: &floated)
      #expect(rows[0][1].windows == [WindowID(41)])
      #expect(rows[0][1].focused == WindowID(41))
    }

    @Test func aWindowOfAFloatLayoutKeepsItsFrame() {
      var state = saved()
      let frame = CGRect(x: 10, y: 20, width: 300, height: 200)
      state.workspaces?[1].layout = .float
      state.workspaces?[1].floatingWindows = [
        SavedState.FloatingMember(id: WindowID(4), frame: frame)
      ]
      var rows = state.rows(count: 2) { _ in false }
      var late = LateHandOver(state, carriedOver: [:], waiting: [WindowID(4): "d"])
      var floated: Set<WindowID> = []
      late.restore([window(41, app: "d")], into: &rows, floated: &floated)
      #expect(rows[0][1].floatingFrame(of: WindowID(41)) == frame)
    }

    @Test func aWindowFloatedOnNoWorkspaceIsFloatedAgain() {
      var state = saved()
      state.floated = [WindowID(5)]
      state.apps?.append(SavedState.WindowApp(id: WindowID(5), processID: 1, bundleID: "e"))
      var rows = state.rows(count: 2) { _ in false }
      var late = LateHandOver(state, carriedOver: [:], waiting: [WindowID(5): "e"])
      var floated: Set<WindowID> = []
      let outcome = late.restore([window(51, app: "e")], into: &rows, floated: &floated)
      #expect(outcome.restored == [WindowID(51)])
      #expect(floated == [WindowID(51)])
      #expect(late.isEmpty)
    }

    @Test func windowsThatOpenInReverseKeepTheirOrder() {
      let state = saved()
      var rows = state.rows(count: 2) { _ in false }
      var late = LateHandOver(
        state, carriedOver: [:], waiting: [WindowID(1): "a", WindowID(2): "b"])
      var floated: Set<WindowID> = []
      late.restore([window(32, app: "b")], into: &rows, floated: &floated)
      late.restore([window(31, app: "a")], into: &rows, floated: &floated)
      #expect(rows[0][0].windows == [WindowID(31), WindowID(32)])
    }

    @Test func afterTheSlotsExpireAWindowOfTheAppIsNew() {
      var (rows, late) = start()
      var floated: Set<WindowID> = []
      late.expireAppSlots()
      late.restore([window(31, app: "a")], into: &rows, floated: &floated)
      #expect(late.isEmpty)
      #expect(rows.location(holding: WindowID(31)) == nil)
    }
  }
}
