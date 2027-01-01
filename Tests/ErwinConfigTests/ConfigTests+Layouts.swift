import ErwinCore
import Testing

@testable import ErwinConfig

@Suite("Config: layouts")
struct ConfigLayoutsTests {
  private static let cycleRefusal =
    "layouts.cycle must list layouts from \"tall\", \"grid\", \"full\", \"hstack\", \"vstack\", "
    + "\"strip\", \"pages\", \"float\", like [\"tall\", \"full\"]"

  @Test func layoutsDefaultToTallAndFullStartingWithTall() throws {
    #expect(
      try Config.parse("").layouts == Config.Layouts(cycle: [.tall, .grid, .full], initial: .tall))
  }

  @Test func parsesLayouts() throws {
    let config = try Config.parse(
      """
      [layouts]
      cycle = ["full", "strip", "tall"]
      default = "strip"
      """)
    #expect(config.layouts == Config.Layouts(cycle: [.full, .strip, .tall], initial: .strip))
  }

  @Test func theNoticeIsOnUnlessTurnedOff() throws {
    #expect(try Config.parse("").layouts.showsNotice)
    #expect(try !Config.parse("[layouts]\nnotice = false").layouts.showsNotice)
  }

  @Test(arguments: [
    (
      "layouts = 1",
      "layouts must be a table: write [layouts] and put cycle, default and notice below it"
    ),
    ("[layouts]\norder = []", "unknown setting 'layouts.order' (use cycle, default or notice)"),
    (
      "[layouts]\ncycle = []",
      cycleRefusal
    ),
    (
      "[layouts]\ncycle = \"tall\"",
      cycleRefusal
    ),
    (
      "[layouts]\ncycle = [\"tall\", \"wide\"]",
      cycleRefusal
    ),
    ("[layouts]\ncycle = [\"tall\", \"tall\"]", "layouts.cycle lists tall twice"),
    ("[layouts]\nnotice = 1", "layouts.notice must be true or false"),
    (
      "[layouts]\ndefault = \"wide\"",
      "layouts.default must be one of \"tall\", \"grid\", \"full\", \"hstack\", \"vstack\", "
        + "\"strip\", \"pages\", \"float\""
    ),
    (
      "[layouts]\ndefault = 1",
      "layouts.default must be one of \"tall\", \"grid\", \"full\", \"hstack\", \"vstack\", "
        + "\"strip\", \"pages\", \"float\""
    ),
  ])
  func rejectsInvalidLayouts(text: String, message: String) {
    #expect(throws: ConfigError.invalid(message)) {
      try Config.parse(text)
    }
  }
}
