import CoreGraphics
import Testing

@testable import ErwinCore

/// Four half windows in 1000 × 600 on a display with another beside it, scrolling between
/// windows 1 and 2 and windows 2 and 3. A quarter of a 500-point window is 125 points.
@Suite("Strip layout: scroll plan at an edge with a neighbour")
struct ScrollPlanNeighbourEdgeTests {
  private static let area = CGRect(x: 0, y: 0, width: 1000, height: 600)

  private func display(neighbours: Set<DisplaySide>) -> DisplayInfo {
    var display = DisplayInfo(id: 1, frame: Self.area, visibleFrame: Self.area)
    display.neighbours = neighbours
    display.parkingEdge = neighbours == [.right] ? .left : .right
    return display
  }

  private func arrangement(focusing window: UInt32) -> [Placement] {
    var workspace = Workspace(layout: .strip)
    for value: UInt32 in [1, 2, 3, 4] { workspace.append(WindowID(value)) }
    workspace.setFocus(WindowID(1))
    workspace.setFocus(WindowID(window))
    return workspace.arrangement(in: Self.area, gaps: LayoutGaps())
  }

  private func plan(from first: UInt32, to last: UInt32, neighbours: Set<DisplaySide>) -> ScrollPlan
  {
    ScrollPlan(
      from: arrangement(focusing: first), to: arrangement(focusing: last),
      on: display(neighbours: neighbours))
  }

  private func x(of window: UInt32, in plan: ScrollPlan, at progress: Double) -> CGFloat? {
    plan.placements(at: progress).first { $0.id == WindowID(window) }?.frame.minX
  }

  @Test func aWindowLeavingTowardANeighbourParksOnceAQuarterOfItIsPast() {
    let scroll = plan(from: 1, to: 3, neighbours: [.left])
    #expect(x(of: 1, in: scroll, at: 0.2) == -100, "it moves with the others")
    #expect(x(of: 1, in: scroll, at: 0.24) == -120)
    #expect(x(of: 1, in: scroll, at: 0.3) == 999, "then it is parked")
    #expect(x(of: 1, in: scroll, at: 1) == 999)
    #expect(x(of: 2, in: scroll, at: 0.3) == 350, "the others go on")
  }

  @Test func aWindowComingInFromANeighbourWaitsParkedThenAppearsAQuarterPast() {
    let scroll = plan(from: 3, to: 1, neighbours: [.left])
    #expect(scroll.start.first { $0.id == WindowID(1) }?.frame.minX == 999)
    #expect(x(of: 1, in: scroll, at: 0.7) == 999)
    #expect(x(of: 1, in: scroll, at: 0.75) == -125)
    #expect(x(of: 1, in: scroll, at: 0.8) == -100)
    #expect(x(of: 1, in: scroll, at: 1) == 0)
  }

  @Test(arguments: [Set<DisplaySide>([.left]), [.right], [.left, .right]])
  func noWindowEverReachesMoreThanAQuarterPastAnEdgeWithANeighbour(
    neighbours: Set<DisplaySide>
  ) {
    for (first, last) in [(1, 3), (3, 1), (1, 4), (4, 1)] as [(UInt32, UInt32)] {
      let scroll = plan(from: first, to: last, neighbours: neighbours)
      for step in 0...100 {
        for placement in scroll.placements(at: Double(step) / 100) {
          let frame = placement.frame
          if neighbours.contains(.left) { #expect(frame.minX >= -125) }
          if neighbours.contains(.right) && frame.minX < 999 { #expect(frame.maxX <= 1125) }
        }
      }
    }
  }

  @Test func aWindowComingInWiderAppearsAQuarterOfItsNewWidthPast() {
    let before = [Placement(id: WindowID(1), frame: CGRect(x: -600, y: 0, width: 500, height: 600))]
    let after = [Placement(id: WindowID(1), frame: CGRect(x: 0, y: 0, width: 800, height: 600))]
    let scroll = ScrollPlan(from: before, to: after, on: display(neighbours: [.left]))
    #expect(scroll.tracks.first?.jump?.entry.minX == -200)
  }

  @Test func aWindowLeavingThroughTheFreeEdgeStillStopsThereAsBefore() {
    let scroll = plan(from: 1, to: 3, neighbours: [.right])
    #expect(x(of: 1, in: scroll, at: 1) == -499)
  }
}
