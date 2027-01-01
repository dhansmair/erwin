import Testing

@testable import ErwinCore

/// The steps on pages, as `devdocs/workspace-model.md` describes them.
@Suite("Workspace: steps on pages")
struct WorkspaceStepsTests {
  typealias Change = (from: String, into: String)

  private func expect(
    _ step: LayoutStep, _ change: Change, limits: PageLimits = PageLimits()
  ) {
    var workspace = Workspace(drawn: change.from, limits: limits)
    #expect(workspace.take(step) == .changed)
    #expect(workspace.drawing == change.into, "from \(change.from)")
  }

  private func expectRefusal(_ step: LayoutStep, on drawing: String, _ outcome: StepOutcome) {
    var workspace = Workspace(drawn: drawing)
    let before = workspace
    #expect(workspace.take(step) == outcome)
    #expect(workspace == before)
  }

  // MARK: - Grow and shrink

  @Test(arguments: [
    ("*A B", "*A │ B"), ("*A B/C", "*A │ B C"), ("A/B/*C D", "A/B *C │ D"),
    ("*A B │ C", "*A │ B │ C"), ("A *B/C/E │ D", "A *B/C │ E │ D"),
    ("A/*B/C D/E", "A/*B C/D/E"), ("A *B", "A │ *B"),
  ])
  func growMakesRoom(change: Change) {
    expect(.grow, change)
  }

  @Test(arguments: [
    ("*A B/C", "*A/B C"), ("*A B │ C", "*A/B C"), ("A *B/C/E │ D", "A *B/C/E/D"),
    ("*A │ B/C D", "*A B/C │ D"), ("*A │ B", "*A B"),
  ])
  func shrinkBringsInWhatIsNext(change: Change) {
    expect(.shrink, change)
  }

  @Test(arguments: [
    (LayoutStep.grow, "*A", StepOutcome.alreadyFull), (.shrink, "*A B", .nothingToPullIn),
    (.shrink, "A/B/*C D", .nothingToPullIn), (.shrink, "A *B", .nothingToPullIn),
  ])
  func aStepThatHasNothingToDoChangesNothing(
    step: LayoutStep, drawing: String, outcome: StepOutcome
  ) {
    expectRefusal(step, on: drawing, outcome)
  }

  @Test(arguments: [
    (LayoutStep.grow, "*A/B C", "*A B C"), (.grow, "*A B C", "*A B │ C"),
    (.grow, "A B *C", "A │ B *C"), (.shrink, "*A B │ C D", "*A B C │ D"),
  ])
  func aFreeThirdColumnIsUsedFirst(step: LayoutStep, from: String, into: String) {
    expect(step, (from, into), limits: PageLimits(rows: 2, columns: 3))
  }

  @Test(arguments: [
    (LayoutStep.shrink, "*A B", "*A/B"), (.grow, "*A/B", "*A B"), (.shrink, "A/B/*C D", "A/B/*C/D"),
    (.move(.left), "A *B", "*B/A"), (.move(.right), "*A B/C", "B/*A/C"),
    (.move(.right), "*A B/C │ D", "B/*A/C │ D"),
  ])
  func aPageMayBeOneStackIfTheLimitsAllowIt(step: LayoutStep, from: String, into: String) {
    expect(step, (from, into), limits: PageLimits(minColumns: 1))
  }

  @Test func aPageKeepsThreeColumnsIfTheLimitsAskForThem() {
    let limits = PageLimits(columns: 3, minColumns: 3)
    expect(.shrink, ("*A B C │ D", "*A/B C D"), limits: limits)
    expect(.move(.right), ("*A B C", "B *A C"), limits: limits)
  }

  // MARK: - Left and right

  @Test(arguments: [
    (LayoutStep.move(.left), "A B/*C", "A/*C B"), (.move(.left), "A *B/C", "*B/A C"),
    (.move(.right), "*A B/C", "B/C *A"), (.move(.right), "A B/*C", "A B │ *C"),
    (.move(.left), "*B/A C", "*B A/C"), (.move(.left), "*B A/C", "*B │ A C"),
    (.move(.right), "A *B │ C D", "A │ *B/C D"),
  ])
  func aMoveGoesToTheColumnOnThatSide(step: LayoutStep, from: String, into: String) {
    expect(step, (from, into))
  }

  @Test(arguments: [Side.left, .right])
  func aWindowAloneHasNowhereToGo(side: Side) {
    expectRefusal(.move(side), on: "*A", .atTheEnd)
  }

  // MARK: - Swap

  @Test(arguments: [
    (LayoutStep.swap(.right), "A/*B C", "A/C *B"), (.swap(.left), "A/*B C", "*B/A C"),
    (.swap(.right), "A B/*C │ D E", "A B │ *C/D E"), (.swap(.left), "A B │ *C D", "A B/*C │ D"),
  ])
  func aSwapTradesPlacesAndPastTheEdgeGoesOverAlone(step: LayoutStep, from: String, into: String) {
    expect(step, (from, into))
  }

  @Test func aSwapStopsAtTheEndsOfTheList() {
    expectRefusal(.swap(.left), on: "*A B │ C", .atTheEnd)
    expectRefusal(.swap(.right), on: "A B │ *C", .atTheEnd)
  }

  // MARK: - Steps back

  @Test(arguments: ["A/*B C", "A *B/C"])
  func shrinkLeadsBackToWhereGrowCameFrom(drawing: String) {
    var workspace = Workspace(drawn: drawing)
    workspace.take(.grow)
    #expect(workspace.drawing == "A *B │ C")
    workspace.take(.shrink)
    #expect(workspace.drawing == drawing)
  }

  @Test func movingTheFocusEndsThat() {
    var workspace = Workspace(drawn: "A/*B C")
    workspace.take(.grow)
    workspace.setFocus(WindowID(1))
    workspace.setFocus(WindowID(2))
    workspace.take(.shrink)
    #expect(workspace.drawing == "A *B/C")
  }

  @Test func aStepOfAnotherKindEndsThat() {
    var workspace = Workspace(drawn: "A/*B C")
    workspace.take(.grow)
    workspace.take(.swap(.left))
    workspace.take(.shrink)
    #expect(workspace.drawing == "*B/A C")
  }

  @Test func aWindowThatOpensEndsThat() {
    var workspace = Workspace(drawn: "A/*B C")
    workspace.take(.grow)
    workspace.append(WindowID(4))
    workspace.take(.shrink)
    #expect(workspace.drawing == "A *B/C │ D")
  }

  /// The way back could lead to a page they don't allow.
  @Test func newLimitsEndThat() {
    var workspace = Workspace(drawn: "*A B C", limits: PageLimits(rows: 2, columns: 3))
    workspace.take(.grow)
    workspace.setPageLimits(PageLimits())
    workspace.take(.shrink)
    #expect(workspace.drawing == "*A/B C")
  }

  /// The columns stay at their places in the list, as after a swap in any other layout.
  @Test(arguments: [LayoutStep.swap(.right), .move(.right)])
  func theStripsColumnsStayWhereTheyAre(step: LayoutStep) {
    var workspace = Workspace(drawn: "A/*B C")
    workspace.setColumns([[1, 2]])
    workspace.take(step)
    #expect(workspace.windows != ids(1, 2, 3))
    #expect(workspace.stripColumns.map(\.count) == [2, 1])
    workspace.take(step.opposite)
    #expect(workspace.stripColumns == [ids(1, 2), ids(3)])
  }

  @Test func aHigherMinimumOpensPagesThatAreOneStack() {
    var workspace = Workspace(drawn: "A/B/C │ *D/E", limits: PageLimits(minColumns: 1))
    workspace.setPageLimits(PageLimits())
    #expect(workspace.drawing == "A/B C │ *D E")
  }

  @Test func anotherLayoutTakesNoStepsBack() {
    var workspace = Workspace(drawn: "A/*B C")
    workspace.take(.grow)
    workspace.layout = .tall
    #expect(workspace.take(.shrink) == nil)
  }
}
