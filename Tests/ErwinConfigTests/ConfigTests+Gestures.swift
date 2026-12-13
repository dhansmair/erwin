import ErwinCore
import Testing

@testable import ErwinConfig

@Suite("Config: gestures")
struct ConfigGesturesTests {
  private static let bindingNames =
    "\"swipe-3\", \"swipe-3-horizontal\", \"swipe-3-vertical\", \"swipe-4\", "
    + "\"swipe-4-horizontal\", \"swipe-4-vertical\""

  private static func notABinding(_ name: String) -> String {
    "\(name) must be \"off\", one of \(bindingNames), or a list of them"
  }

  private static func clash(_ gesture: String, _ action: String, axis: String) -> String {
    "gestures.overview takes \(gesture), which gestures.\(action) takes too with "
      + "workspaces.axis = \"\(axis)\": give the overview other fingers or a direction"
  }

  @Test func eachGestureSettingTakesOneAListOrNone() throws {
    let config = try Config.parse(
      """
      [gestures]
      workspaces = "swipe-4-vertical"
      scroll = "off"
      overview = ["swipe-3-vertical", "swipe-4-horizontal"]
      """)
    let bindings = config.gestures.bindings
    #expect(bindings[.workspaces].map(\.rawValue) == ["swipe-4-vertical"])
    #expect(bindings[.scroll].isEmpty)
    #expect(bindings[.overview].map(\.rawValue) == ["swipe-3-vertical", "swipe-4-horizontal"])
  }

  @Test func byDefaultThreeFingersSwitchAndScrollAndTheOverviewHasNoSwipe() throws {
    #expect(try Config.parse("").gestures.bindings == GestureBindings())
    #expect(GestureBindings()[.overview].isEmpty)
  }

  @Test(arguments: [
    (
      "gestures = 3",
      "gestures must be a table: write [gestures] and put workspaces, scroll, overview, "
        + "swipe-distance and overview-distance below it"
    ),
    (
      "[gestures]\nswype = 3",
      "unknown setting 'gestures.swype' (use workspaces, scroll, overview, swipe-distance or "
        + "overview-distance)"
    ),
    ("[gestures]\nworkspaces = \"swipe-2\"", notABinding("gestures.workspaces")),
    ("[gestures]\nscroll = false", notABinding("gestures.scroll")),
    ("[gestures]\noverview = [\"swipe-4\", 4]", notABinding("gestures.overview")),
    (
      "[gestures]\noverview = \"swipe-3\"\n[workspaces]\naxis = \"vertical\"",
      clash("swipe-3-vertical", "workspaces", axis: "vertical")
    ),
    (
      "[gestures]\noverview = \"swipe-3-horizontal\"",
      clash("swipe-3-horizontal", "workspaces", axis: "horizontal")
    ),
    (
      "[gestures]\noverview = \"swipe-3-horizontal\"\n[workspaces]\naxis = \"vertical\"",
      clash("swipe-3-horizontal", "scroll", axis: "vertical")
    ),
    (
      "[gestures]\nswipe-distance = 0.05",
      "gestures.swipe-distance must be a number of trackpad widths, 0.1 to 1.0"
    ),
    (
      "[gestures]\nswipe-distance = \"0.3\"",
      "gestures.swipe-distance must be a number of trackpad widths, 0.1 to 1.0"
    ),
    (
      "[gestures]\noverview-distance = 1.5",
      "gestures.overview-distance must be a number of trackpad heights, 0.1 to 1.0"
    ),
  ])
  func rejectsInvalidGestures(text: String, message: String) {
    #expect(throws: ConfigError.invalid(message)) {
      try Config.parse(text)
    }
  }

  @Test(arguments: ["swipe = true", "fingers = 3"])
  func aRemovedSettingNamesWhatReplacedIt(line: String) {
    let key = line.prefix { $0 != " " }
    let message =
      "gestures.\(key) was replaced by gestures.workspaces and gestures.scroll, each a swipe "
      + "such as \"swipe-3\" or \"swipe-4\", or \"off\""
    #expect(throws: ConfigError.invalid(message)) {
      try Config.parse("[gestures]\n\(line)")
    }
  }

  @Test func aYesOrNoForTheOverviewAsksForASwipe() {
    let message = "gestures.overview is now a swipe such as \"swipe-4\", or \"off\""
    #expect(throws: ConfigError.invalid(message)) {
      try Config.parse("[gestures]\noverview = false")
    }
  }

  /// `config set` checks the whole config again, so changing the axis can't make a clash either.
  @Test func anAxisThatMakesTheOverviewClashIsRejected() throws {
    let config = try Config.parse("[gestures]\noverview = \"swipe-3\"")
    #expect(
      throws: ConfigError.invalid(Self.clash("swipe-3-vertical", "workspaces", axis: "vertical"))
    ) {
      try config.setting(.string("vertical"), at: ["workspaces", "axis"])
    }
  }
}
