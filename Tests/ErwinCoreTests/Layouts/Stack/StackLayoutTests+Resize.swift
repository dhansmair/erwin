import CoreGraphics
import Testing

@testable import ErwinCore

/// Three windows in 900 × 600: 300 wide each in the hstack, 200 high each in the vstack.
@Suite("Resizing a stack with the mouse")
struct StackLayoutResizeTests {
  private let area = CGRect(x: 0, y: 0, width: 900, height: 600)
  private let hstack = StackLayout(axis: .horizontal)
  private let vstack = StackLayout(axis: .vertical)

  private func widths(after frame: CGRect, of index: Int) throws -> [CGFloat] {
    let updated = try #require(
      hstack.state(afterResizing: index, to: frame, count: 3, in: area))
    return hstack.frames(count: 3, in: area, state: updated).map(\.width)
  }

  private func heights(after frame: CGRect, of index: Int) throws -> [CGFloat] {
    let updated = try #require(
      vstack.state(afterResizing: index, to: frame, count: 3, in: area))
    return vstack.frames(count: 3, in: area, state: updated).map(\.height)
  }

  @Test func inAnHStackARightEdgeMovesTheDividerAfterTheWindow() throws {
    #expect(
      try widths(after: CGRect(x: 0, y: 0, width: 400, height: 600), of: 0) == [400, 200, 300])
  }

  @Test func inAnHStackALeftEdgeMovesTheDividerBeforeTheWindow() throws {
    #expect(
      try widths(after: CGRect(x: 200, y: 0, width: 400, height: 600), of: 1) == [200, 400, 300])
  }

  @Test func inAVStackABottomEdgeMovesTheDividerBelowTheWindow() throws {
    #expect(
      try heights(after: CGRect(x: 0, y: 0, width: 900, height: 300), of: 0) == [300, 100, 200])
  }

  @Test func inAVStackATopEdgeMovesTheDividerAboveTheWindow() throws {
    #expect(
      try heights(after: CGRect(x: 0, y: 300, width: 900, height: 300), of: 2) == [200, 100, 300])
  }

  @Test func aDividerStopsShortOfSqueezingTheNeighbourAway() throws {
    #expect(
      try widths(after: CGRect(x: 0, y: 0, width: 590, height: 600), of: 0) == [540, 60, 300])
  }

  @Test(arguments: [
    CGRect(x: 20, y: 0, width: 280, height: 600),  // the area's left edge
    CGRect(x: 0, y: 0, width: 300, height: 500),  // the bottom edge, across the stack
    CGRect(x: 30, y: 0, width: 300, height: 600),  // moved, not resized
  ])
  func anHStackIgnoresEdgesThatAreNotDividers(frame: CGRect) {
    #expect(hstack.state(afterResizing: 0, to: frame, count: 3, in: area) == nil)
  }

  @Test(arguments: [
    CGRect(x: 0, y: 20, width: 900, height: 180),  // the area's top edge
    CGRect(x: 0, y: 0, width: 700, height: 200),  // the right edge, across the stack
    CGRect(x: 0, y: 30, width: 900, height: 200),  // moved, not resized
  ])
  func aVStackIgnoresEdgesThatAreNotDividers(frame: CGRect) {
    #expect(vstack.state(afterResizing: 0, to: frame, count: 3, in: area) == nil)
  }
}
