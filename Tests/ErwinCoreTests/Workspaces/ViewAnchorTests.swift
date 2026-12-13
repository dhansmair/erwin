import Testing

@testable import ErwinCore

@Suite("View anchor")
struct ViewAnchorTests {
  @Test(arguments: [
    (ViewAnchor<Int>.start(2), ViewAnchor<String>.start("2")),
    (.end(2), .end("2")),
  ])
  func mappingKeepsTheEdge(anchor: ViewAnchor<Int>, mapped: ViewAnchor<String>) {
    #expect(anchor.map(String.init) == mapped)
    #expect(anchor.flatMap { String($0) } == mapped)
    #expect(mapped.window == "2")
  }

  @Test func aWindowTheTransformDoesntKnowGivesNoAnchor() {
    #expect(ViewAnchor<Int>.end(2).flatMap { _ -> Int? in nil } == nil)
  }
}
