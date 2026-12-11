import Testing

@testable import ErwinRuntime

@Suite("Paths")
struct PathsTests {
  @Test func defaultsToHomeDirectory() {
    #expect(Paths.socketPath(environment: [:], home: "/Users/x") == "/Users/x/.erwin/erwin.sock")
  }

  @Test func environmentOverrideWins() {
    let env = ["ERWIN_SOCKET": "/tmp/custom.sock"]
    #expect(Paths.socketPath(environment: env, home: "/Users/x") == "/tmp/custom.sock")
  }

  @Test func emptyOverrideIsIgnored() {
    let env = ["ERWIN_SOCKET": ""]
    #expect(Paths.socketPath(environment: env, home: "/Users/x") == "/Users/x/.erwin/erwin.sock")
  }

  @Test(arguments: [
    ("/Users/x/.erwin/erwin.sock", "/Users/x/.erwin/erwin.log"),
    ("/tmp/other.sock", "/tmp/other.log"),
    ("/tmp/socket", "/tmp/socket.log"),
  ])
  func theLogSitsNextToTheSocket(socketPath: String, expected: String) {
    #expect(Paths.logPath(socketPath: socketPath) == expected)
  }

  @Test(arguments: [
    ("/Users/x/.erwin/erwin.sock", "/Users/x/.erwin/erwin.state.json"),
    ("/tmp/odd", "/tmp/odd.state.json"),
  ])
  func theStateFileSitsNextToTheSocket(socketPath: String, expected: String) {
    #expect(Paths.statePath(socketPath: socketPath) == expected)
  }

  @Test func theRestoreMarkerSitsNextToTheStateFile() {
    #expect(
      Paths.restoreMarkerPath(socketPath: "/tmp/odd") == "/tmp/odd.state.json.restoring")
  }

  @Test(arguments: [[:], ["ERWIN_CONFIG": ""]])
  func configDefaultsToDotConfig(environment: [String: String]) {
    #expect(
      Paths.configPath(environment: environment, home: "/Users/x")
        == "/Users/x/.config/erwin/erwin.toml")
  }

  @Test func configEnvironmentOverrideWins() {
    let env = ["ERWIN_CONFIG": "/tmp/other.toml"]
    #expect(Paths.configPath(environment: env, home: "/Users/x") == "/tmp/other.toml")
  }
}
