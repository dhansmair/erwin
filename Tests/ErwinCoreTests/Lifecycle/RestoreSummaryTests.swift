import Testing

@testable import ErwinCore

@Suite("Restore summary")
struct RestoreSummaryTests {
  @Test(arguments: [
    (
      RestoreSummary(workspaces: 4, windows: 11, matchedByApp: 2, waiting: 1),
      "Restored 4 workspaces, 11 windows (2 matched by app, 1 waiting)"
    ),
    (
      RestoreSummary(workspaces: 1, windows: 1, matchedByApp: 0, waiting: 0),
      "Restored 1 workspace, 1 window"
    ),
    (
      RestoreSummary(workspaces: 2, windows: 3, matchedByApp: 0, waiting: 2),
      "Restored 2 workspaces, 3 windows (2 waiting)"
    ),
  ])
  func theMessageSaysWhatWasTakenOver(summary: RestoreSummary, message: String) {
    #expect(summary.message == message)
  }
}
