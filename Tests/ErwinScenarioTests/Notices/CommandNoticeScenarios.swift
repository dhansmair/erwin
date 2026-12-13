import ErwinCore
import ErwinProtocol
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// A command that failed from a hotkey shows as a notification: `erwin` sees no terminal and
/// asks erwind to post its error.
@Suite("Command notices")
@MainActor
struct CommandNoticeScenarios {
  private static let workspaceError = "workspace 9 does not exist (use 1 to 4)"

  private func send(_ request: Request, to scenario: Scenario) -> Response {
    CommandRouter(manager: scenario.harness.manager).respond(to: request)
  }

  @Test func aFailedCommandIsPosted() async {
    let scenario = await Scenario(openAtStart: spread([1, 2]))

    let response = send(
      .notice(command: "workspace focus 9", error: Self.workspaceError), to: scenario)
    #expect(response == .ok)
    #expect(
      scenario.notifier.posted == [
        Notice(
          key: "command", title: "Command failed: erwin workspace focus 9",
          body: Self.workspaceError, opening: .log)
      ])
  }

  /// A click on the notice opens the log, which says what failed.
  @Test func theLogSaysWhatFailed() async {
    let scenario = await Scenario(openAtStart: spread([1, 2]))

    _ = send(.notice(command: "workspace focus 9", error: Self.workspaceError), to: scenario)
    #expect(
      scenario.logged(
        "command failed - erwin workspace focus 9 - \(Self.workspaceError) - run without a terminal"
      ))
  }

  @Test func theSameFailureAtOnceIsPostedOnce() async {
    let scenario = await Scenario(openAtStart: spread([1, 2]))

    _ = send(.notice(command: "workspace focus 9", error: Self.workspaceError), to: scenario)
    _ = send(.notice(command: "workspace focus 9", error: Self.workspaceError), to: scenario)
    #expect(scenario.notifier.posted.count == 1)
  }

  @Test func anotherCommandWithTheSameErrorIsPostedAtOnce() async {
    let scenario = await Scenario(openAtStart: spread([1, 2]))

    _ = send(.notice(command: "workspace focus 9", error: Self.workspaceError), to: scenario)
    _ = send(
      .notice(command: "window move-to-workspace 9", error: Self.workspaceError), to: scenario)
    #expect(scenario.notifier.posted.count == 2)
  }

  /// erwind refuses every command until it has the permission, and that refusal is worth seeing.
  @Test func aFailureIsPostedWithoutThePermission() async {
    let scenario = await Scenario(openAtStart: spread([1]), gate: FakeGate(isTrusted: false))

    _ = send(.notice(command: "window focus next", error: "no permission"), to: scenario)
    #expect(scenario.notifier.posted.map(\.title) == ["Command failed: erwin window focus next"])
  }
}
