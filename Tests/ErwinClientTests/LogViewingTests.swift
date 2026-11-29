import ErwinClient
import Testing

@Suite("LogViewing")
struct LogViewingTests {
  @Test func aTerminalFollowsTheLogAcrossRestarts() {
    #expect(
      LogViewing.tailArguments(path: "/logs/erwin.log", isTerminal: true)
        == ["tail", "-n", "50", "-F", "/logs/erwin.log"])
  }

  @Test func withoutATerminalItPrintsTheEndAndExits() {
    #expect(
      LogViewing.tailArguments(path: "/logs/erwin.log", isTerminal: false)
        == ["tail", "-n", "50", "/logs/erwin.log"])
  }
}
