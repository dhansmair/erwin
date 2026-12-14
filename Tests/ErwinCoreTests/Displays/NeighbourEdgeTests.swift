import CoreGraphics
import Testing

@testable import ErwinCore

@Suite("NeighbourEdge")
struct NeighbourEdgeTests {
  @Test(arguments: [(600, 150), (1271, 317), (2524, 631)] as [(CGFloat, CGFloat)])
  func aWindowMayReachAQuarterOfItsWidthPast(width: CGFloat, reach: CGFloat) {
    #expect(NeighbourEdge.reach(width: width) == reach)
  }

  @Test(arguments: [600, 1271, 2524] as [CGFloat])
  func theReachStaysUnderTheThirdMacOSPullsBackFrom(width: CGFloat) {
    #expect(NeighbourEdge.reach(width: width) < width * 0.33)
  }
}
