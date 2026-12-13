import CoreGraphics
import Testing

@testable import ErwinCore

/// Four half windows in 1000 × 600, the view at window 2: it can rest at windows 1, 2 and 3
/// (offsets 0, 500 and 1000). A distance of 0.5 trackpad widths moves the view a display's width.
@Suite("OverviewViewSwipe")
struct OverviewViewSwipeTests {
  private static let area = CGRect(x: 0, y: 0, width: 1000, height: 600)
  private static let distance = 0.5

  private func makeSwipe() throws -> OverviewViewSwipe {
    let display = DisplayInfo(id: 1, frame: Self.area, visibleFrame: Self.area)
    var workspace = Workspace(layout: .strip)
    for value in UInt32(1)...4 { workspace.append(WindowID(value)) }
    workspace.view = .start(WindowID(2))
    let scroll = try #require(
      ViewScroll(views: workspace.views(in: Self.area, gaps: LayoutGaps()), on: display))
    return OverviewViewSwipe(display: DisplayKey("laptop"), number: 3, scroll: scroll)
  }

  @Test func itBeginsAtTheCurrentView() throws {
    #expect(try makeSwipe().offset == 500)
  }

  @Test(arguments: [(-0.125, CGFloat(750)), (0.125, 250), (-5, 1000), (5, 0)])
  func theViewFollowsTheFingersWithinItsEnds(travel: Double, offset: CGFloat) throws {
    var swipe = try makeSwipe()
    swipe.move(travel: travel, distance: Self.distance)
    #expect(swipe.offset == offset)
  }

  @Test(arguments: [
    (-0.2, 0.0, ViewAnchor.start(WindowID(3))), (0.2, 0, .start(WindowID(1))),
    (-0.05, 0, .start(WindowID(2))), (-0.05, -3, .start(WindowID(3))),
  ])
  func onReleaseItSettlesOnAView(travel: Double, velocity: Double, anchor: ViewAnchor<WindowID>)
    throws
  {
    var swipe = try makeSwipe()
    swipe.move(travel: travel, distance: Self.distance)
    #expect(swipe.end(velocity: velocity, distance: Self.distance).anchor == anchor)
  }

  @Test func settlingWhereItBeganIsTheCurrentView() throws {
    #expect(try makeSwipe().end(velocity: 0, distance: Self.distance).isCurrent)
  }
}
