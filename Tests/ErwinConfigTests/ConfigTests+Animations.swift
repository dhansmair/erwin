import Testing

@testable import ErwinConfig

@Suite("Config: animations")
struct ConfigAnimationsTests {
  @Test func parsesAnimations() throws {
    let config = try Config.parse(
      """
      [animations]
      swap = 0
      drag-preview = 120
      retile = 400
      drop = 150
      """)
    #expect(
      config.animations == Config.Animations(swap: 0, dragPreview: 120, retile: 400, drop: 150))
  }

  @Test(arguments: [
    (
      "[animations]\nswap = -1", "animations.swap must be a whole number of milliseconds, 0 to 1000"
    ),
    (
      "[animations]\ndrag-preview = 1001",
      "animations.drag-preview must be a whole number of milliseconds, 0 to 1000"
    ),
    (
      "[animations]\nretile = 1001",
      "animations.retile must be a whole number of milliseconds, 0 to 1000"
    ),
    (
      "[animations]\ndrop = -1",
      "animations.drop must be a whole number of milliseconds, 0 to 1000"
    ),
  ])
  func rejectsDurationsOutOfRange(text: String, message: String) {
    #expect(throws: ConfigError.invalid(message)) {
      try Config.parse(text)
    }
  }
}
