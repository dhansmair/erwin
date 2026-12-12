import CoreGraphics
import Testing

@testable import ErwinCore

extension SavedStateTests {
  @Suite("Saved state carried over to another boot's windows")
  struct CarryingOver {
    private let frame = CGRect(x: 1, y: 2, width: 300, height: 200)

    /// Workspace 1, in the strip: windows 1, 2, 3 (2 focused, 3 a quarter); workspace 2: window 4;
    /// window 9 floated on none.
    private func state() -> SavedState {
      var row = WorkspaceRow(count: 2)
      for raw in [1, 2, 3] as [UInt32] { row[0].insert(WindowID(raw)) }
      row[0].setFocus(WindowID(2))
      row[0].layout = .strip
      row[0].update(\.strip) { state, _ in
        state.setSize(.quarter, of: WindowID(3))
      }
      row[1].insert(WindowID(4))
      return SavedState(
        row: row, floated: [WindowID(9)], tilingEnabled: true,
        originalFrames: [WindowID(1): frame, WindowID(4): frame], seen: [WindowID(1), WindowID(4)])
    }

    @Test func aMatchedWindowKeepsItsPlaceAndFocusUnderTheNewID() throws {
      let carried = state().carriedOver(by: [
        WindowID(1): WindowID(31), WindowID(2): WindowID(32), WindowID(3): WindowID(33),
        WindowID(4): WindowID(34),
      ])
      let row = carried.row(count: 2) { _ in true }
      #expect(row[0].windows == [WindowID(31), WindowID(32), WindowID(33)])
      #expect(row[0].focused == WindowID(32))
      #expect(row[0].layout == .strip)
      #expect(row[1].windows == [WindowID(34)])
    }

    @Test func theLayoutsStateStartsAfresh() {
      let carried = state().carriedOver(by: [WindowID(3): WindowID(33)])
      #expect(carried.row(count: 2) { _ in true }[0].layoutStates == LayoutStates())
    }

    @Test func aWindowWithoutAMatchIsGone() {
      let carried = state().carriedOver(by: [WindowID(1): WindowID(31), WindowID(4): WindowID(34)])
      let row = carried.row(count: 2) { _ in true }
      #expect(row[0].windows == [WindowID(31)])
      #expect(row[0].focused == nil)
      #expect(carried.floatedOnNoWorkspace.isEmpty)
    }

    @Test func swappedIDsDontCollide() {
      let carried = state().carriedOver(by: [WindowID(1): WindowID(2), WindowID(2): WindowID(1)])
      #expect(carried.row(count: 2) { _ in true }[0].windows == [WindowID(2), WindowID(1)])
    }

    @Test func whereAWindowWasBeforeErwindMovedItDoesntComeAlong() {
      let carried = state().carriedOver(by: [WindowID(1): WindowID(31)])
      #expect(carried.originalFrames.isEmpty)
      #expect(carried.seenWindows == [WindowID(31)])
    }
  }
}
