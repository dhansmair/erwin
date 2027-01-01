import ErwinCore
import ErwinProtocol
import Testing

@testable import ErwinClient

@Suite("CommandLineParser: tiling commands")
struct CommandLineParserTilingTests {
  private static let focusTargets = "next|prev|master|left|right|next-tab|prev-tab"

  private static let tilingCommands: [([String], Request)] = [
    (["window", "focus", "next"], Request.focus(.next)),
    (["window", "focus", "prev"], Request.focus(.prev)),
    (["window", "focus", "master"], Request.focus(.main)),
    (["window", "focus", "next-tab"], Request.focusTab(.next)),
    (["window", "focus", "prev-tab"], Request.focusTab(.prev)),
    (
      ["window", "focus", "next-tab", "--within", "display"],
      Request.focusTab(.next, within: .display)
    ),
    (["window", "focus", "--within", "all", "prev-tab"], Request.focusTab(.prev, within: .all)),
    (["window", "focus", "next", "--within", "display"], Request.focus(.next, within: .display)),
    (["window", "focus", "--within", "all", "prev"], Request.focus(.prev, within: .all)),
    (
      ["window", "focus", "next", "--within", "workspace"], Request.focus(.next, within: .workspace)
    ),
    (["window", "focus", "left"], Request.focusSide(.left)),
    (["window", "move", "right"], Request.move(.right)),
    (["window", "swap", "next"], Request.swap(.next)),
    (["window", "swap", "prev"], Request.swap(.prev)),
    (["window", "swap", "master"], Request.swap(.main)),
    (["window", "promote"], Request.promote),
    (["window", "demote"], Request.demote),
    (["layout", "set", "tall"], Request.layout(.set(.tall))),
    (["layout", "set", "full"], Request.layout(.set(.full))),
    (["layout", "set", "strip"], Request.layout(.set(.strip))),
    (["layout", "next"], Request.layout(.next)),
    (["window", "shrink"], Request.shrink),
    (["window", "grow"], Request.grow),
    (["layout", "ratio", "+0.05"], Request.ratio(0.05)),
    (["layout", "ratio", "-0.05"], Request.ratio(-0.05)),
    (["layout", "ratio", "+1"], Request.ratio(1)),
    (["window", "float", "on"], Request.float(.on)),
    (["window", "float", "off"], Request.float(.off)),
    (["window", "float", "toggle"], Request.float(.toggle)),
    (["tiling", "on"], Request.tiling(.on)),
    (["tiling", "off"], Request.tiling(.off)),
    (["tiling", "toggle"], Request.tiling(.toggle)),
    (["workspace", "retile"], Request.retile),
    (["workspace", "focus", "prev"], Request.workspace(.prev)),
    (["workspace", "focus", "next"], Request.workspace(.next)),
    (["workspace", "focus", "3"], Request.workspace(.number(3))),
    (["workspace", "focus", "next", "--within", "all"], Request.workspace(.next, within: .all)),
    (
      ["workspace", "focus", "--within", "display", "prev"],
      Request.workspace(.prev, within: .display)
    ),
    (["window", "move-to-workspace", "next"], Request.moveToWorkspace(.next, follow: false)),
    (
      ["window", "move-to-workspace", "2", "--follow"],
      Request.moveToWorkspace(.number(2), follow: true)
    ),
    (
      ["window", "move-to-workspace", "--follow", "prev"],
      Request.moveToWorkspace(.prev, follow: true)
    ),
    (
      ["window", "move-to-workspace", "next", "--within", "all"],
      Request.moveToWorkspace(.next, follow: false, within: .all)
    ),
    (
      ["window", "move-to-workspace", "--within", "display", "prev", "--follow"],
      Request.moveToWorkspace(.prev, follow: true, within: .display)
    ),
    (["display", "focus", "prev"], Request.display(.prev)),
    (["display", "focus", "next"], Request.display(.next)),
    (["display", "focus", "2"], Request.display(.number(2))),
    (["window", "move-to-display", "next"], Request.moveToDisplay(.next, follow: false)),
    (
      ["window", "move-to-display", "2", "--follow"],
      Request.moveToDisplay(.number(2), follow: true)
    ),
    (
      ["window", "move-to-display", "--follow", "prev"], Request.moveToDisplay(.prev, follow: true)
    ),
    (["workspace", "move-to-display", "next"], Request.moveWorkspaceToDisplay(.next)),
    (["workspace", "move-to-display", "2"], Request.moveWorkspaceToDisplay(.number(2))),
  ]

  @Test(arguments: tilingCommands)
  func parsesEveryTilingCommand(arguments: [String], expected: Request) throws {
    #expect(try CommandLineParser.parse(arguments) == Invocation(request: expected))
  }

  @Test(arguments: [
    (
      ["window", "focus"], "window focus takes one target (\(focusTargets)) and optionally --within"
    ),
    (["window", "focus", "up"], "unknown window focus argument 'up' (use \(focusTargets))"),
    (
      ["window", "focus", "next", "prev"],
      "window focus takes one target (\(focusTargets)) and optionally --within"
    ),
    (
      ["window", "focus", "next-tab", "x"],
      "window focus takes one target (\(focusTargets)) and optionally --within"
    ),
    (
      ["window", "focus", "master", "--within", "all"],
      "window focus takes --within only with prev and next, not 'master'"
    ),
    (
      ["window", "focus", "next", "--within", "everywhere"],
      "unknown window focus --within 'everywhere' (use workspace|display|all)"
    ),
    (
      ["window", "focus", "left", "--within", "all"],
      "window focus takes --within only with prev and next, not 'left'"
    ),
    (["window", "move"], "window move takes exactly one argument: left|right"),
    (["window", "move", "next"], "unknown window move argument 'next' (use left|right)"),
    (["window", "swap"], "window swap takes exactly one argument: next|prev|master"),
    (["window", "swap", "up"], "unknown window swap argument 'up' (use next|prev|master)"),
    (
      ["layout", "set"],
      "layout set takes exactly one argument: tall|grid|full|hstack|vstack|strip|pages|float"
    ),
    (
      ["layout", "set", "wide"],
      "unknown layout set argument 'wide' (use tall|grid|full|hstack|vstack|strip|pages|float)"
    ),
    (
      ["layout", "set", "next"],
      "unknown layout set argument 'next' (use tall|grid|full|hstack|vstack|strip|pages|float)"
    ),
    (["layout", "ratio"], "layout ratio takes exactly one argument, such as +0.05 or -0.05"),
    (["layout", "ratio", "0.05"], "layout ratio must be a signed number such as +0.05 or -0.05"),
    (["layout", "ratio", "+abc"], "layout ratio must be a signed number such as +0.05 or -0.05"),
    (["layout", "ratio", "+inf"], "layout ratio must be a signed number such as +0.05 or -0.05"),
    (["layout", "ratio", "+nan"], "layout ratio must be a signed number such as +0.05 or -0.05"),
    (
      ["layout", "ratio", "+0.05", "+0.05"],
      "layout ratio takes exactly one argument, such as +0.05 or -0.05"
    ),
    (["window", "float"], "window float takes exactly one argument: on|off|toggle"),
    (["window", "float", "yes"], "unknown window float argument 'yes' (use on|off|toggle)"),
    (["tiling"], "tiling takes exactly one argument: on|off|toggle"),
    (["tiling", "maybe"], "unknown tiling argument 'maybe' (use on|off|toggle)"),
    (["workspace", "retile", "now"], "workspace retile takes no arguments"),
    (
      ["workspace", "focus"],
      "workspace focus takes one target (prev|next|<n>) and optionally --within"
    ),
    (
      ["workspace", "focus", "prev", "next"],
      "workspace focus takes one target (prev|next|<n>) and optionally --within"
    ),
    (
      ["workspace", "focus", "next", "--follow"],
      "workspace focus takes one target (prev|next|<n>) and optionally --within"
    ),
    (
      ["workspace", "focus", "next", "--within", "workspace"],
      "unknown workspace focus --within 'workspace' (use display|all)"
    ),
    (
      ["workspace", "focus", "3", "--within", "all"],
      "workspace focus takes --within only with prev and next, not '3'"
    ),
    (
      ["workspace", "focus", "0"],
      "unknown workspace focus argument '0' (use prev|next|<n>, where n starts at 1)"
    ),
    (
      ["workspace", "focus", "left"],
      "unknown workspace focus argument 'left' (use prev|next|<n>, where n starts at 1)"
    ),
    (
      ["workspace", "focus", "down"],
      "unknown workspace focus argument 'down' (use prev|next|<n>, where n starts at 1)"
    ),
    (
      ["window", "move-to-workspace"],
      "window move-to-workspace takes one target (prev|next|<n>) and optionally --follow and --within"
    ),
    (
      ["window", "move-to-workspace", "--follow"],
      "window move-to-workspace takes one target (prev|next|<n>) and optionally --follow and --within"
    ),
    (
      ["window", "move-to-workspace", "1", "2"],
      "window move-to-workspace takes one target (prev|next|<n>) and optionally --follow and --within"
    ),
    (
      ["window", "move-to-workspace", "1", "--follow", "--follow"],
      "window move-to-workspace takes one target (prev|next|<n>) and optionally --follow and --within"
    ),
    (
      ["window", "move-to-workspace", "next", "--within", "all", "--within", "all"],
      "window move-to-workspace takes one target (prev|next|<n>) and optionally --follow and --within"
    ),
    (
      ["window", "move-to-workspace", "next", "--within"],
      "window move-to-workspace --within takes display|all"
    ),
    (
      ["window", "move-to-workspace", "next", "--within", "workspace"],
      "unknown window move-to-workspace --within 'workspace' (use display|all)"
    ),
    (
      ["window", "move-to-workspace", "2", "--within", "all"],
      "window move-to-workspace takes --within only with prev and next, not '2'"
    ),
    (
      ["window", "move-to-workspace", "-1"],
      "unknown window move-to-workspace argument '-1' (use prev|next|<n>, where n starts at 1)"
    ),
    (["display", "focus"], "display focus takes exactly one argument: prev|next|<n>"),
    (["display", "focus", "1", "2"], "display focus takes exactly one argument: prev|next|<n>"),
    (
      ["display", "focus", "0"],
      "unknown display focus argument '0' (use prev|next|<n>, where n starts at 1)"
    ),
    (
      ["display", "focus", "left"],
      "unknown display focus argument 'left' (use prev|next|<n>, where n starts at 1)"
    ),
    (
      ["window", "move-to-display"],
      "window move-to-display takes one target (prev|next|<n>) and optionally --follow"
    ),
    (
      ["window", "move-to-display", "1", "2", "--follow"],
      "window move-to-display takes one target (prev|next|<n>) and optionally --follow"
    ),
    (
      ["window", "move-to-display", "0"],
      "unknown window move-to-display argument '0' (use prev|next|<n>, where n starts at 1)"
    ),
    (
      ["workspace", "move-to-display"],
      "workspace move-to-display takes exactly one argument: prev|next|<n>"
    ),
    (
      ["workspace", "move-to-display", "2", "--follow"],
      "workspace move-to-display takes exactly one argument: prev|next|<n>"
    ),
    (
      ["workspace", "move-to-display", "x"],
      "unknown workspace move-to-display argument 'x' (use prev|next|<n>, where n starts at 1)"
    ),
  ])
  func rejectsBadArgumentsAndNamesTheValidChoices(arguments: [String], message: String) {
    #expect(throws: CommandLineError.usage(message)) {
      try CommandLineParser.parse(arguments)
    }
  }

}
