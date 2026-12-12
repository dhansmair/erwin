import ErwinCore
import Testing

@testable import ErwinConfig

@Suite("Config: slides")
struct ConfigSlidesTests {
  @Test func theWindowsSlideByDefault() throws {
    #expect(try Config.parse("").slides.mode == .windows)
  }

  @Test(arguments: SlideMode.allCases)
  func parsesEachMode(mode: SlideMode) throws {
    let config = try Config.parse("[slides]\nmode = \"\(mode.rawValue)\"")
    #expect(config.slides.mode == mode)
  }

  @Test func refusesAnotherMode() {
    #expect(throws: ConfigError.self) { try Config.parse("[slides]\nmode = \"movie\"") }
  }
}
