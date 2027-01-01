import CoreGraphics
import Testing

@testable import ErwinCore

@Suite("The nearest window beside another")
struct NearestBesideTests {
  /// 1 on the left half; 2 above 3 on the right one.
  private let placements = [
    Placement(id: WindowID(1), frame: CGRect(x: 0, y: 0, width: 500, height: 800)),
    Placement(id: WindowID(2), frame: CGRect(x: 500, y: 0, width: 500, height: 400)),
    Placement(id: WindowID(3), frame: CGRect(x: 500, y: 400, width: 500, height: 400)),
  ]

  private func nearest(_ side: Side, of window: UInt32, used: [WindowID] = []) -> WindowID? {
    NearestBeside(side, of: WindowID(window), among: placements, used: used).window
  }

  @Test func ofTwoAsNearItIsTheLastUsedOrTheFirst() {
    #expect(nearest(.right, of: 1, used: ids(1, 3, 2)) == WindowID(3))
    #expect(nearest(.right, of: 1) == WindowID(2))
  }

  @Test func theWindowInTheSameColumnIsOnNoSide() {
    #expect(nearest(.left, of: 3) == WindowID(1))
    #expect(nearest(.right, of: 2) == nil)
    #expect(nearest(.left, of: 1) == nil)
  }

  @Test func theNearestColumnComesFirstAndThenTheNearestHeight() {
    let grid = [0, 1, 2].flatMap { column in
      [0, 1].map { row in
        Placement(
          id: WindowID(UInt32(column * 2 + row + 1)),
          frame: CGRect(x: column * 300, y: row * 400, width: 300, height: 400))
      }
    }
    let beside = NearestBeside(.left, of: WindowID(6), among: grid, used: ids(6, 3, 1))
    #expect(beside.window == WindowID(4))
  }

  @Test func windowsThatOverlapStillHaveSides() {
    let floating = [
      Placement(id: WindowID(1), frame: CGRect(x: 0, y: 0, width: 500, height: 400)),
      Placement(id: WindowID(2), frame: CGRect(x: 200, y: 50, width: 500, height: 400)),
    ]
    let beside = NearestBeside(.right, of: WindowID(1), among: floating, used: [])
    #expect(beside.window == WindowID(2))
  }

  @Test func aWindowThatIsNowhereHasNoNeighbour() {
    #expect(nearest(.left, of: 9) == nil)
  }
}
