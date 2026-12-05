import Testing

@testable import ErwinConfig

@Suite("Config: focus")
struct ConfigFocusTests {
  @Test func tabsAreSkippedUnlessWalkedWithin() throws {
    #expect(try Config.parse("").focus.tabs == .skip)
    #expect(try Config.parse("[focus]\ntabs = \"within\"").focus.tabs == .within)
    #expect(try Config.parse("[focus]\ntabs = \"skip\"").focus.tabs == .skip)
  }

  @Test func floatingWindowsAreWalkedUnlessSkipped() throws {
    #expect(try Config.parse("").focus.floating == .within)
    #expect(try Config.parse("[focus]\nfloating = \"skip\"").focus.floating == .skip)
    #expect(try Config.parse("[focus]\nfloating = \"within\"").focus.floating == .within)
  }

  @Test(arguments: [
    ("[focus]\ntabs = \"all\"", "focus.tabs must be one of \"skip\", \"within\""),
    ("[focus]\ntabs = true", "focus.tabs must be one of \"skip\", \"within\""),
    ("[focus]\nfloating = \"no\"", "focus.floating must be one of \"skip\", \"within\""),
    ("[focus]\norder = 1", "unknown setting 'focus.order' (use tabs or floating)"),
  ])
  func rejectsInvalidFocus(text: String, message: String) {
    #expect(throws: ConfigError.invalid(message)) { try Config.parse(text) }
  }
}
