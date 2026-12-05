import CoreGraphics
import ErwinCore
import ErwinProtocol
import Testing

@testable import ErwinIndicators

/// The display's visible area is 2200 × 1400 points, a hundred times the 22 × 14 thumbnails, so a
/// floating window at (400, 325) of 1000 × 700 shows at (4, 3) of 10 × 7 in its thumbnail.
@Suite("Workspace map floating windows")
struct WorkspaceMapFloatingTests {
  private static let area = CGRect(x: 0, y: 25, width: 2200, height: 1400)
  private static let floating = CGRect(x: 400, y: 325, width: 1000, height: 700)
  private static let inThumbnail = CGRect(x: 4, y: 3, width: 10, height: 7)

  private func floatingSnapshot(
    counts: [Int], current: Int = 0, layout: LayoutKind = .tall,
    floating frames: [WindowID: CGRect]
  ) -> IndicatorSnapshot {
    var floating = snapshot(counts: counts, current: current, layout: layout)
    floating.displayArea = Self.area
    floating.floatingFrames = frames
    return floating
  }

  private func windows(of snapshot: IndicatorSnapshot, at index: Int = 0) throws -> [CGRect] {
    try #require(WorkspaceMap(snapshot, height: 14)).thumbnails[index].windows.map(\.frame)
  }

  @Test func aFloatedWindowShowsWhereItIsAboveTheTiledOnes() throws {
    var floated = floatingSnapshot(counts: [3], floating: [WindowID(3): Self.floating])
    floated.row[0].float(WindowID(3))
    #expect(
      try windows(of: floated) == [
        CGRect(x: 1, y: 1, width: 10, height: 12), CGRect(x: 12, y: 1, width: 9, height: 12),
        Self.inThumbnail,
      ])
  }

  @Test func inTheFloatLayoutEveryWindowShowsWhereItIs() throws {
    let other = CGRect(x: 1100, y: 25, width: 1100, height: 1400)
    let float = floatingSnapshot(
      counts: [2], layout: .float,
      floating: [WindowID(1): Self.floating, WindowID(2): other])
    #expect(
      try windows(of: float) == [Self.inThumbnail, CGRect(x: 11, y: 0, width: 11, height: 14)])
  }

  @Test func aParkedWorkspacesFloatingWindowSitsInItsThumbnail() throws {
    let parked = floatingSnapshot(
      counts: [1, 1], layout: .float, floating: [WindowID(2): Self.floating])
    #expect(try windows(of: parked, at: 1) == [Self.inThumbnail.offsetBy(dx: 24, dy: 0)])
  }

  @Test func aFocusedFloatingWindowShowsFocusAndIsDrawnLast() throws {
    var focused = floatingSnapshot(counts: [3], floating: [WindowID(3): Self.floating])
    focused.row[0].float(WindowID(3))
    focused.row[0].setFocus(WindowID(1))
    focused.row[0].setFocus(WindowID(3))
    let thumbnail = try #require(WorkspaceMap(focused, height: 14)).thumbnails[0]
    #expect(thumbnail.focusedIndex == 2)
    #expect(thumbnail.drawingOrder.last == 2)
  }

  @Test func aFocusedFloatingWindowNotShownLeavesTheFocusOnTheTiledOne() throws {
    var offDisplay = floatingSnapshot(
      counts: [3], floating: [WindowID(3): CGRect(x: 2300, y: 325, width: 1000, height: 700)])
    offDisplay.row[0].float(WindowID(3))
    offDisplay.row[0].setFocus(WindowID(2))
    offDisplay.row[0].setFocus(WindowID(3))
    let thumbnail = try #require(WorkspaceMap(offDisplay, height: 14)).thumbnails[0]
    #expect(thumbnail.windows.count == 2)
    #expect(thumbnail.focusedIndex == 1)
  }

  @Test(arguments: [
    ([1, 2, 3], [2, 1, 0]), ([3, 1, 2], [1, 0, 2]), ([1, 3, 2], [1, 2, 0]),
  ])
  func windowsAreDrawnBackToFrontAsTheyAreStacked(frontToBack: [UInt32], order: [Int]) throws {
    var stacked = floatingSnapshot(counts: [3], floating: [WindowID(3): Self.floating])
    stacked.row[0].float(WindowID(3))
    stacked.stackingOrder = frontToBack.map(WindowID.init)
    let map = try #require(WorkspaceMap(stacked, height: 14))
    #expect(map.thumbnails[0].drawingOrder == order)
  }

  @Test func windowsTheStackingDoesNotListAreAtTheBackInListOrder() throws {
    var partly = floatingSnapshot(counts: [3], floating: [WindowID(3): Self.floating])
    partly.row[0].float(WindowID(3))
    partly.stackingOrder = [WindowID(2)]
    let map = try #require(WorkspaceMap(partly, height: 14))
    #expect(map.thumbnails[0].drawingOrder == [0, 2, 1])
  }

  @Test func aFloatingWindowHasItsAppsIcon() throws {
    var floated = floatingSnapshot(
      counts: [1], layout: .float, floating: [WindowID(1): Self.floating])
    floated.apps = [WindowID(1): IndicatorSnapshot.App(processID: 101, name: "Firefox")]
    let map = try #require(WorkspaceMap(floated, height: 14))
    #expect(map.thumbnails[0].windows.map(\.processID) == [101])
  }

  @Test func aWindowPartlyOffTheDisplayIsCutAtTheThumbnailsEdge() throws {
    let partly = CGRect(x: 1700, y: 1025, width: 1000, height: 700)
    let float = floatingSnapshot(counts: [1], layout: .float, floating: [WindowID(1): partly])
    #expect(try windows(of: float) == [CGRect(x: 17, y: 10, width: 5, height: 4)])
  }

  @Test(arguments: [
    CGRect(x: 2300, y: 325, width: 1000, height: 700),
    CGRect(x: 400, y: -800, width: 300, height: 700),
  ])
  func aWindowOffTheDisplayIsLeftOut(frame: CGRect) throws {
    let float = floatingSnapshot(counts: [1], layout: .float, floating: [WindowID(1): frame])
    #expect(try windows(of: float).isEmpty)
  }

  @Test func aWindowWithoutAFrameIsLeftOut() throws {
    #expect(try windows(of: floatingSnapshot(counts: [2], layout: .float, floating: [:])).isEmpty)
  }

  @Test func withoutTheDisplaysAreaNoFloatingWindowShows() throws {
    var unknown = floatingSnapshot(
      counts: [1], layout: .float, floating: [WindowID(1): Self.floating])
    unknown.displayArea = nil
    #expect(try windows(of: unknown).isEmpty)
  }

  @Test func aFloatingWindowIsInWholePoints() throws {
    let uneven = CGRect(x: 333.3, y: 351.7, width: 777.7, height: 555.5)
    let float = floatingSnapshot(counts: [1], layout: .float, floating: [WindowID(1): uneven])
    let edges = try windows(of: float).flatMap { [$0.minX, $0.minY, $0.maxX, $0.maxY] }
    #expect(!edges.isEmpty)
    #expect(edges.allSatisfy { $0 == $0.rounded() })
  }
}
