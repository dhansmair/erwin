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

  @Test func aWorkspaceIsNamedBesideTheOtherSettings() throws {
    let workspaces = try Config.parse(
      """
      [workspaces.1]
      name = "Mail"
      [workspaces]
      count = 6
      [workspaces.99]
      name = "🌐"
      """
    ).workspaces
    #expect(workspaces == Config.Workspaces(count: 6, names: [1: "Mail", 99: "🌐"]))
  }

  @Test(arguments: [
    ("\\U0001F4EC", "📬"), ("  Mail ", "Mail"), ("", nil), ("  ", nil),
    (String(repeating: "👩‍💻", count: 30), String(repeating: "👩‍💻", count: 30)),
  ])
  func readsAName(written: String, name: String?) throws {
    let config = try Config.parse("[workspaces.1]\nname = \"\(written)\"")
    #expect(config.workspaces.names[1] == name)
  }

  @Test(arguments: [
    "3", "\"Mail\\nbox\"", "\"\(String(repeating: "a", count: 31))\"",
  ])
  func rejectsAnInvalidName(written: String) {
    #expect(
      throws: ConfigError.invalid("workspaces.1.name must be one line of at most 30 characters")
    ) { try Config.parse("[workspaces.1]\nname = \(written)") }
  }

  @Test(arguments: ["0", "100", "01"])
  func rejectsANumberNoWorkspaceHas(number: String) {
    #expect(
      throws: ConfigError.invalid(
        "workspaces.\(number): name a workspace by its number, 1 to 99")
    ) { try Config.parse("[workspaces.\(number)]\nname = \"Mail\"") }
  }

  @Test func rejectsAnUnknownSettingOfAWorkspace() {
    #expect(throws: ConfigError.invalid("unknown setting 'workspaces.1.nmae' (use name)")) {
      try Config.parse("[workspaces.1]\nnmae = \"Mail\"")
    }
  }

  @Test func aNameIsSetAndTakenAwayByPath() throws {
    let path = try Config.settingPath("workspaces.1.name")
    let named = try Config().setting(.string("Mail"), at: path)
    #expect(named.workspaces.names == [1: "Mail"])
    #expect(named.value(at: path) == .string("Mail"))
    #expect(try named.setting(.string(""), at: path) == Config())
  }
}
