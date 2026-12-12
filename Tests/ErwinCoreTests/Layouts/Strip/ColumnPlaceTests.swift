import Testing

@testable import ErwinCore

@Suite("Strip layout: where a window sits")
struct ColumnPlaceTests {
  /// Only exact widths are named full or half; one a resize left near them reads differently,
  /// since the commands treat it differently.
  @Test(arguments: [
    (1000, "full"), (500, "half"), (700, "70%"), (998, "99.8%"), (502, "50.2%"), (100, "10%"),
  ])
  func theWidthReadsAsItCounts(width: Int, name: String) {
    #expect(ColumnPlace(width: width, position: 0, count: 1).description == name)
  }

  @Test func aColumnOfSeveralSaysWhereTheWindowIs() {
    #expect(
      ColumnPlace(width: 333, position: 1, count: 3).description
        == "33.3%, 2nd of 3 in its column")
  }
}
