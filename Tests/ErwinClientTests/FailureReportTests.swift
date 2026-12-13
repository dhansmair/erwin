import ErwinClient
import ErwinProtocol
import Testing

@Suite struct FailureReportTests {
  private static let error = Response.error("workspace 9 does not exist (use 1 to 4)")

  @Test(arguments: [
    FailureReport.Outcome.answered(error), .answered(.declined("no window to focus")),
    .answered(.ok), .serverNotRunning,
  ])
  func aTerminalReadsTheErrorItself(outcome: FailureReport.Outcome) {
    #expect(
      FailureReport.choose(after: outcome, command: "workspace focus 9", isTerminal: true) == .none)
  }

  @Test func withoutATerminalErwindPostsAnError() {
    let report = FailureReport.choose(
      after: .answered(Self.error), command: "workspace focus 9", isTerminal: false)
    #expect(
      report
        == .byServer(
          .notice(command: "workspace focus 9", error: "workspace 9 does not exist (use 1 to 4)")))
  }

  @Test(arguments: [
    Response.declined("no window to focus"), .ok, .message("reloaded"),
  ])
  func withoutATerminalNothingElseIsPosted(response: Response) {
    #expect(
      FailureReport.choose(
        after: .answered(response), command: "window focus next", isTerminal: false)
        == .none)
  }

  @Test func withoutATerminalOrErwindErwinPostsItself() {
    let report = FailureReport.choose(
      after: .serverNotRunning, command: "window focus next", isTerminal: false)
    #expect(
      report
        == .here(
          title: "erwind isn't running",
          body: "`erwin window focus next` needs it. Start it with `erwin start`."))
  }
}
