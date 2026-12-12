import CoreGraphics
import Testing

@testable import ErwinCore

/// A window on its own in a half column and two sharing the next one, in 1000 × 600, the first
/// two trading places.
@Suite("Strip layout: scroll plan sizes")
struct ScrollPlanSizesTests {
  private static let area = CGRect(x: 0, y: 0, width: 1000, height: 600)
  private let display = DisplayInfo(id: 1, frame: Self.area, visibleFrame: Self.area)
  private let left = CGRect(x: 0, y: 0, width: 500, height: 600)
  private let rightTop = CGRect(x: 500, y: 0, width: 500, height: 300)
  private let rightBottom = CGRect(x: 500, y: 300, width: 500, height: 300)

  private func plan(_ before: [CGRect], _ after: [CGRect]) -> ScrollPlan {
    let placements = { (frames: [CGRect]) in
      frames.enumerated().map { Placement(id: WindowID(UInt32($0.offset + 1)), frame: $0.element) }
    }
    return ScrollPlan(from: placements(before), to: placements(after), on: display)
  }

  private func track(of window: UInt32, in plan: ScrollPlan) throws -> Track {
    try #require(plan.tracks.first { $0.id == WindowID(window) })
  }

  @Test func windowsInViewAtBothEndsChangeSizeAlongTheWay() throws {
    let swap = plan([left, rightTop, rightBottom], [rightTop, left, rightBottom])
    #expect(try track(of: 1, in: swap).sizes == Track.Sizes(start: left.size, end: rightTop.size))
    #expect(try track(of: 2, in: swap).sizes == Track.Sizes(start: rightTop.size, end: left.size))
    let halfway = swap.placements(at: 0.5).first { $0.id == WindowID(1) }?.frame.height
    #expect(halfway == 450, "a swipe sees the size change too")
  }

  @Test func aWindowThatStaysPutTakesNoPart() {
    let swap = plan([left, rightTop, rightBottom], [rightTop, left, rightBottom])
    #expect(!swap.windows.contains(WindowID(3)))
  }

  @Test func aPointOfDifferenceKeepsOneSize() throws {
    let rightHalfAPointNarrower = CGRect(x: 500, y: 0, width: 499, height: 600)
    let scroll = plan([left], [rightHalfAPointNarrower])
    #expect(try track(of: 1, in: scroll).sizes == nil)
  }
}
