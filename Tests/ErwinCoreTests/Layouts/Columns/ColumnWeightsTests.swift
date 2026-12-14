import Testing

@testable import ErwinCore

@Suite("ColumnWeights")
struct ColumnWeightsTests {
  @Test func settingRowWeightsKeepsTheRowsFurtherDown() {
    var weights = ColumnWeights(rows: [[], [1, 2, 3]])
    weights.setRows([4, 5], inColumn: 1)
    weights.setRows([6], inColumn: 3)
    #expect(weights.rows == [[], [4, 5, 3], [], [6]])
  }

  @Test func rowWeightsArePaddedWithOnesAndCut() {
    let weights = ColumnWeights(rows: [[2], [3, 4, 5]])
    #expect(weights.rows(inColumn: 0, count: 3) == [2, 1, 1])
    #expect(weights.rows(inColumn: 1, count: 2) == [3, 4])
    #expect(weights.rows(inColumn: 7, count: 2) == [1, 1])
  }
}
