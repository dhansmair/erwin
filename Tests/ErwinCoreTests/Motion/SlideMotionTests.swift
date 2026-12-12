import Testing

@testable import ErwinCore

@Suite("SlideMotion")
struct SlideMotionTests {
  @Test(arguments: [ScrollDirection.next, .prev])
  func workspacesSideBySideSlide(direction: ScrollDirection) {
    #expect(SlideMotion(direction, along: .horizontal) == .slides(direction))
  }

  @Test(arguments: [ScrollDirection.next, .prev])
  func workspacesOneAboveTheOtherJump(direction: ScrollDirection) {
    #expect(SlideMotion(direction, along: .vertical) == .jumps)
  }
}
