import Testing

@testable import ErwinCore

@Suite("WorkspaceTarget")
struct WorkspaceTargetTests {
  @Test(arguments: [
    (WorkspaceTarget.prev, 0, 3, ScrollDirection.prev),
    (.next, 3, 0, .next),
    (.number(3), 0, 2, .next),
    (.number(1), 2, 0, .prev),
  ])
  func aTargetScrollsTheRowItsWay(
    target: WorkspaceTarget, source: Int, index: Int, direction: ScrollDirection
  ) {
    #expect(target.direction(from: source, to: index) == direction)
  }

  @Test(arguments: [
    (ListTarget.next, WorkspaceTarget?.some(.next)), (.prev, .prev), (.main, nil),
  ])
  func aWindowWalkStepsOnToAWorkspaceItsWay(target: ListTarget, expected: WorkspaceTarget?) {
    #expect(WorkspaceTarget(stepping: target) == expected)
  }

  @Test(arguments: [(WorkspaceTarget.prev, true), (.next, true), (.number(2), false)])
  func onlyPrevAndNextStep(target: WorkspaceTarget, isStep: Bool) {
    #expect(target.isStep == isStep)
  }
}
