import CoreGraphics
import Testing

@testable import ErwinCore

@Suite("The stack layouts")
struct StackLayoutTests {
  private let area = CGRect(x: 0, y: 0, width: 900, height: 600)
  private let hstack = StackLayout(axis: .horizontal)
  private let vstack = StackLayout(axis: .vertical)

  @Test func hstackPutsTheWindowsSideBySideLeftToRight() {
    #expect(
      hstack.frames(count: 3, in: area) == [
        CGRect(x: 0, y: 0, width: 300, height: 600),
        CGRect(x: 300, y: 0, width: 300, height: 600),
        CGRect(x: 600, y: 0, width: 300, height: 600),
      ])
  }

  @Test func vstackPutsTheWindowsAboveEachOtherTopToBottom() {
    #expect(
      vstack.frames(count: 3, in: area) == [
        CGRect(x: 0, y: 0, width: 900, height: 200),
        CGRect(x: 0, y: 200, width: 900, height: 200),
        CGRect(x: 0, y: 400, width: 900, height: 200),
      ])
  }

  @Test func theGapsAreAroundAndBetweenTheWindows() {
    let gaps = LayoutGaps(inner: 10, outer: 20)
    #expect(
      hstack.frames(count: 3, in: area, gaps: gaps) == [
        CGRect(x: 20, y: 20, width: 280, height: 560),
        CGRect(x: 310, y: 20, width: 280, height: 560),
        CGRect(x: 600, y: 20, width: 280, height: 560),
      ])
    #expect(
      vstack.frames(count: 3, in: area, gaps: gaps) == [
        CGRect(x: 20, y: 20, width: 860, height: 180),
        CGRect(x: 20, y: 210, width: 860, height: 180),
        CGRect(x: 20, y: 400, width: 860, height: 180),
      ])
  }

  @Test(arguments: [StackLayout.Axis.horizontal, .vertical])
  func oneWindowFillsTheAreaAndNoneGetsNoFrames(axis: StackLayout.Axis) {
    let layout = StackLayout(axis: axis)
    #expect(layout.frames(count: 1, in: area) == [area])
    #expect(layout.frames(count: 0, in: area).isEmpty)
  }

  @Test func theWeightsSetTheSizes() {
    let wide = StackLayoutState(weights: ColumnWeights(columns: [2, 1]))
    #expect(hstack.frames(count: 2, in: area, state: wide).map(\.width) == [600, 300])
    let tall = StackLayoutState(weights: ColumnWeights(rows: [[2, 1]]))
    #expect(vstack.frames(count: 2, in: area, state: tall).map(\.height) == [400, 200])
  }

  @Test func eachStackKeepsItsOwnSizes() {
    var states = LayoutStates()
    states.hstack = StackLayoutState(weights: ColumnWeights(columns: [2, 1]))
    #expect(states.vstack == StackLayoutState())
  }
}
