import ErwinCore
import Testing

@testable import ErwinConfig

@Suite("Config: slides")
struct ConfigSlidesTests {
  @Test func theWindowsSlideByDefaultAndPicturesShrinkToNineTenths() throws {
    #expect(try Config.parse("").slides == Config.Slides(mode: .windows, scale: 0.9))
  }

  @Test func parsesTheScale() throws {
    #expect(try Config.parse("[slides]\nscale = 1").slides.scale == 1)
  }

  @Test(arguments: [0.4, 1.1])
  func refusesAScaleOutOfRange(scale: Double) {
    #expect(throws: ConfigError.self) { try Config.parse("[slides]\nscale = \(scale)") }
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
