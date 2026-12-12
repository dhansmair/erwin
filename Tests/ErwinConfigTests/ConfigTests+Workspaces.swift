import ErwinCore
import Testing

@testable import ErwinConfig

@Suite("Config: workspaces")
struct ConfigWorkspacesTests {
  @Test func theWorkspacesLieSideBySideUnlessSaidOtherwise() throws {
    #expect(try Config.parse("").workspaces.axis == .horizontal)
    #expect(try Config.parse("[workspaces]\naxis = \"vertical\"").workspaces.axis == .vertical)
    #expect(try Config.parse("[workspaces]\naxis = \"horizontal\"").workspaces.axis == .horizontal)
  }

  @Test func theAxisIsKeptWithTheOtherSettings() throws {
    let workspaces = try Config.parse("[workspaces]\ncount = 6\naxis = \"vertical\"").workspaces
    #expect(workspaces == Config.Workspaces(count: 6, showsNotice: false, axis: .vertical))
  }

  @Test(arguments: [
    (
      "[workspaces]\naxis = \"diagonal\"",
      "workspaces.axis must be one of \"horizontal\", \"vertical\""
    ),
    ("[workspaces]\naxis = 1", "workspaces.axis must be one of \"horizontal\", \"vertical\""),
  ])
  func rejectsAnInvalidAxis(text: String, message: String) {
    #expect(throws: ConfigError.invalid(message)) { try Config.parse(text) }
  }
}
