import CoreGraphics
import Testing

@testable import ErwinCore

/// One display. Workspace 1, in view, tiles windows 1 and 2 and floats 3 and 4; workspace 2,
/// parked, tiles 5 and floats 6. Each card's windows are listed from the bottom up.
@Suite("OverviewScene: the stacking")
struct OverviewSceneStackingTests {
  private let display = DisplayInfo(
    id: 1, frame: CGRect(x: 0, y: 0, width: 1000, height: 600),
    visibleFrame: CGRect(x: 0, y: 25, width: 1000, height: 575))

  private var rows: DisplayRows {
    var rows = DisplayRows(keys: [display.key], configured: [[1, 2]])
    rows[0][0].sync(eligible: ids(1, 2, 3, 4))
    rows[0][0].float(WindowID(3))
    rows[0][0].float(WindowID(4))
    rows[0][1].sync(eligible: ids(5, 6))
    rows[0][1].float(WindowID(6))
    rows[0][1].rememberFloatingFrames([
      Placement(id: WindowID(6), frame: CGRect(x: 100, y: 100, width: 300, height: 200))
    ])
    return rows
  }

  private func cards(frontToBack: [UInt32]) -> [[WindowID]] {
    let scene = OverviewScene(
      rows: rows, displays: [display], gaps: LayoutGaps(), style: OverviewStyle(),
      stackingOrder: frontToBack.map(WindowID.init)
    ) { windowID in
      WindowInfo(
        id: windowID, processID: 100, appName: "App",
        frame: CGRect(x: 300, y: 200, width: 200, height: 150))
    }
    return scene.rows[0].cards.map { $0.windows.map(\.id) }
  }

  @Test(arguments: [
    ([3, 4, 1, 2, 6, 5], [[2, 1, 4, 3], [5, 6]]),
    ([1, 4, 2, 3, 5, 6], [[3, 2, 4, 1], [6, 5]]),
  ])
  func eachCardStacksItsWindowsAsTheWindowServerDoes(
    frontToBack: [UInt32], bottomUp: [[UInt32]]
  ) {
    #expect(cards(frontToBack: frontToBack) == bottomUp.map { $0.map(WindowID.init) })
  }

  @Test func aWindowTheWindowServerDoesNotListGoesBeneath() {
    #expect(cards(frontToBack: [4, 3, 1, 5]) == [ids(2, 1, 3, 4), ids(6, 5)])
  }

  @Test func withoutAStackingTheTiledWindowsComeInListOrderThenTheFloatingOnes() {
    #expect(cards(frontToBack: []) == [ids(1, 2, 3, 4), ids(5, 6)])
  }
}
