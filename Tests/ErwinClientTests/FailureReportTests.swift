import ErwinClient
import ErwinProtocol
import Testing

@Suite struct FailureReportTests {
  private static let message = "workspace 9 does not exist (use 1 to 4)"
  private static let focus = FailureReport.Command.request(.workspace(.number(9)))
  private static let failed = FailureReport.here(
    title: "Command failed: erwin workspace focus 9", body: message)

  private func choose(
    _ outcome: FailureReport.Outcome, of command: FailureReport.Command = focus,
    isTerminal: Bool = false
  ) -> FailureReport {
    FailureReport.choose(
      after: outcome, of: command, text: "workspace focus 9", isTerminal: isTerminal)
  }

  @Test(arguments: [
    FailureReport.Outcome.answered(.error(message)), .answered(.declined("no window to focus")),
    .answered(.ok), .serverNotRunning, .failed("bad reply"),
  ])
  func aTerminalReadsTheErrorItself(outcome: FailureReport.Outcome) {
    #expect(choose(outcome, isTerminal: true) == .none)
  }

  @Test func withoutATerminalErwindPostsAnErrorOrElseErwin() {
    #expect(
      choose(.answered(.error(Self.message)))
        == .byServer(
          .notice(command: "workspace focus 9", error: Self.message), fallback: Self.failed))
  }

  @Test(arguments: [Response.declined("no window to focus"), .ok, .message("reloaded")])
  func withoutATerminalNothingElseIsPosted(response: Response) {
    #expect(choose(.answered(response)) == .none)
  }

  @Test func withoutErwindErwinPostsItself() {
    #expect(
      choose(.serverNotRunning)
        == .here(
          title: "erwind isn't running",
          body: "erwin workspace focus 9 needs it. Start it with erwin start."))
  }

  @Test func aRequestThatWentWrongOnTheWayIsPostedHere() {
    #expect(
      choose(.failed("no answer in time"))
        == .here(title: "Command failed: erwin workspace focus 9", body: "no answer in time"))
  }

  /// `start`, `stop` and `restart` fail when erwind is missing, so erwind can't post for them.
  @Test(arguments: [DaemonCommand.start, .stop, .restart])
  func aDaemonCommandIsPostedHere(command: DaemonCommand) {
    #expect(choose(.answered(.error(Self.message)), of: .daemon(command)) == Self.failed)
  }

  /// Scripts run these, often many times a minute; a hotkey doesn't.
  @Test(arguments: [
    FailureReport.Command.request(.list), .request(.status), .request(.ping),
    .request(.configGet(nil)), .request(.debugWindows), .daemon(.status),
  ])
  func aQueryIsNeverPosted(command: FailureReport.Command) {
    #expect(choose(.answered(.error(Self.message)), of: command) == .none)
    #expect(choose(.serverNotRunning, of: command) == .none)
  }

  @Test(arguments: [
    ("a", "a", Duration.seconds(3), true), ("a", "a", .seconds(10), false),
    ("a", "b", .seconds(3), false),
  ])
  func aNoticePostedHereIsHeldBackOnlyWhenItRepeatsAtOnce(
    text: String, last: String, elapsed: Duration, repeats: Bool
  ) {
    #expect(FailureReport.repeats(text, last: last, elapsed: elapsed) == repeats)
  }
}
