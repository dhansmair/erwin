import ErwinCore
import Testing

@testable import ErwinConfig

@Suite("Config: overview")
struct ConfigOverviewTests {
  @Test func theOverviewHasDefaults() throws {
    let config = try Config.parse("")
    #expect(
      config.overview
        == Config.Overview(
          shrink: 0.85, spread: 1.1, blur: 2, pictures: .still, wrapAt: 4, columnLength: 3))
    #expect(config.animations.overview == 300)
  }

  @Test func parsesTheOverview() throws {
    let config = try Config.parse(
      """
      [overview]
      shrink = 0.9
      spread = 1
      blur = 0
      pictures = "live"
      wrap-at = 0
      column-length = 5

      [animations]
      overview = 0
      """)
    #expect(
      config.overview
        == Config.Overview(
          shrink: 0.9, spread: 1, blur: 0, pictures: .live, wrapAt: 0, columnLength: 5))
    #expect(config.animations.overview == 0)
  }

  @Test(arguments: OverviewPictures.allCases)
  func parsesEachKindOfPictures(pictures: OverviewPictures) throws {
    let config = try Config.parse("[overview]\npictures = \"\(pictures.rawValue)\"")
    #expect(config.overview.pictures == pictures)
  }

  @Test func theStyleTakesTheOverviewAndItsAnimation() throws {
    let config = try Config.parse(
      """
      [overview]
      shrink = 0.7
      spread = 1.2
      blur = 10
      pictures = "live"
      wrap-at = 3
      column-length = 4

      [workspaces]
      axis = "vertical"

      [animations]
      overview = 250
      """)
    let style = OverviewStyle(config)
    #expect(style.wrapAt == 3)
    #expect(style.columnLength == 4)
    #expect(style.axis == .vertical)
    #expect(style.pictures == .live)
    #expect(style.shrink == 0.7)
    #expect(style.spread == 1.2)
    #expect(style.blur == 10)
    #expect(style.duration == .milliseconds(250))
  }

  @Test(arguments: [
    ("[overview]\nshrink = 0.4", "overview.shrink must be a number, 0.5 to 1.0"),
    ("[overview]\nshrink = 1.1", "overview.shrink must be a number, 0.5 to 1.0"),
    ("[overview]\nspread = 0.9", "overview.spread must be a number, 1.0 to 1.5"),
    ("[overview]\nspread = 2", "overview.spread must be a number, 1.0 to 1.5"),
    ("[overview]\nblur = -1", "overview.blur must be a number of points, 0.0 to 30.0"),
    ("[overview]\nwrap-at = 13", "overview.wrap-at must be a whole number of workspaces, 0 to 12"),
    ("[overview]\nwrap-at = 2.5", "overview.wrap-at must be a whole number of workspaces, 0 to 12"),
    (
      "[overview]\ncolumn-length = 0",
      "overview.column-length must be a whole number of workspaces, 1 to 12"
    ),
    (
      "[overview]\ncolumn-length = 13",
      "overview.column-length must be a whole number of workspaces, 1 to 12"
    ),
    (
      "[animations]\noverview = 1001",
      "animations.overview must be a whole number of milliseconds, 0 to 1000"
    ),
    (
      "[overview]\npictures = \"moving\"",
      "overview.pictures must be one of \"live\", \"still\", \"outlines\""
    ),
    (
      "[overview]\npictures = true",
      "overview.pictures must be one of \"live\", \"still\", \"outlines\""
    ),
    (
      "[overview]\nzoom = 2",
      "unknown setting 'overview.zoom' (use shrink, spread, blur, pictures, wrap-at or column-length)"
    ),
    // Taken out before a release: darkening the blurred wallpaper changed its contrast.
    (
      "[overview]\ndim = 0.06",
      "unknown setting 'overview.dim' (use shrink, spread, blur, pictures, wrap-at or column-length)"
    ),
  ])
  func rejectsWhatItCantUse(text: String, message: String) {
    #expect(throws: ConfigError.invalid(message)) {
      try Config.parse(text)
    }
  }
}
