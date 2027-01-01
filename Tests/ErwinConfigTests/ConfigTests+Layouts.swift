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

  @Test func thePagesMinimumIsTwoUnlessSetOtherwise() throws {
    #expect(try Config.parse("").layouts.pages.minColumns == 2)
    let config = try Config.parse("[layouts.pages]\nmin-columns = 1")
    #expect(PageLimits(config.layouts.pages) == PageLimits(minColumns: 1))
  }

  @Test func pagesTakeTwoColumnsOfTwoUnlessSetOtherwise() throws {
    #expect(try Config.parse("").layouts.pages == Config.Layouts.Pages(rows: 2, maxColumns: 2))
    let config = try Config.parse("[layouts.pages]\nrows = 3\nmax-columns = 3")
    #expect(config.layouts.pages == Config.Layouts.Pages(rows: 3, maxColumns: 3))
  }

  @Test(arguments: [
    (
      "layouts = 1",
      "layouts must be a table: write [layouts] and put cycle, default, notice and pages below it"
    ),
    (
      "[layouts]\norder = []",
      "unknown setting 'layouts.order' (use cycle, default, notice or pages)"
    ),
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
    ("[layouts.pages]\nrows = 0", "layouts.pages.rows must be a whole number, 1 to 4"),
    ("[layouts.pages]\nmax-columns = 1", "layouts.pages.max-columns must be 2 or 3"),
    (
      "[layouts.pages]\nmin-columns = 0",
      "layouts.pages.min-columns must be a whole number, 1 to 3"
    ),
    (
      "[layouts.pages]\ncolumns = 2",
      "unknown setting 'layouts.pages.columns' (use rows, max-columns or min-columns)"
    ),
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
