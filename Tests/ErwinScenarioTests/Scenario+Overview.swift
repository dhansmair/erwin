import ErwinConfig
import ErwinCore
import ErwinTestSupport

/// The overview's scenes: display 1 shows workspace 1 (windows 1 and 2); workspace 2 holds window
/// 3, parked; display 2, above, shows workspace 5 (window 4). Window 1 has the focus.
extension Scenario {
  static func overview(config: Config = Config()) async -> Scenario {
    let scenario = await Scenario(
      displays: [FakeDisplays.main, FakeDisplays.secondary],
      workspaces: [1: [1, 2], 2: [3], 5: [4]], showing: [1, 5], config: config)
    await scenario.focus(1)
    return scenario
  }
}
