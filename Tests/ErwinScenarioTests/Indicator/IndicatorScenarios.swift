import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinProtocol
import ErwinTestSupport
import Testing

@testable import ErwinServer

@Suite("Indicator updates")
@MainActor
struct IndicatorScenarios {
  private func scenario(
    config: Config = Config(), configFile: FakeConfigFile? = nil, isTrusted: Bool = true
  ) async -> Scenario {
    await Scenario(
      openAtStart: spread([1, 2]), config: config, configFile: configFile,
      gate: FakeGate(isTrusted: isTrusted))
  }

  @Test func itShowsTheStateFromTheStartAndWhenPermissionArrives() async {
    let scenario = await scenario(isTrusted: false)
    #expect(scenario.indicator.shown.count == 1)
    #expect(scenario.indicator.shown.last?.tiling == .waitingForPermission)
    await scenario.grantPermission()
    let last = scenario.indicator.shown.last
    #expect(last?.tiling == .on)
    #expect(last?.row.currentIndex == 0)
    #expect(last?.row.count == 4)
    #expect(last?.row[0].count == 2)
  }

  @Test func itFollowsSwitchesLayoutsAndTiling() async {
    let scenario = await scenario()
    await scenario.command("workspace focus 3")
    #expect(scenario.indicator.shown.last?.row.currentIndex == 2)
    await scenario.command("layout next")
    #expect(scenario.indicator.shown.last?.row.current.layout == .grid)
    await scenario.command("tiling off")
    #expect(scenario.indicator.shown.last?.tiling == .off)
  }

  @Test func itCountsWindowsThatOpenAndClose() async {
    let scenario = await scenario()
    await scenario.open(makeWindow(id: 9))
    #expect(scenario.indicator.shown.last?.row[0].count == 3)
    await scenario.close(1)
    #expect(scenario.indicator.shown.last?.row[0].count == 2)
  }

  @Test func itIsToldAboutFocusButNotAboutNothing() async {
    let scenario = await scenario()
    await scenario.command("window focus next")
    await scenario.focus(2)
    #expect(scenario.indicator.shown.last?.row.current.focused == WindowID(2))
    let count = scenario.indicator.shown.count
    await scenario.focus(2)
    await scenario.command("workspace focus 1")
    #expect(scenario.indicator.shown.count == count)
  }

  @Test func reloadingTheConfigReachesTheIndicators() async {
    let textOff = Config.Indicators(text: .init(isEnabled: false))
    let scenario = await scenario(configFile: FakeConfigFile(.config(Config(indicators: textOff))))
    #expect(scenario.indicator.shown.last?.settings.text.isEnabled == true)
    await scenario.command("config reload")
    #expect(scenario.indicator.shown.last?.settings == textOff)
  }

  @Test func settingTheConfigReachesTheIndicators() async {
    let scenario = await scenario(isTrusted: false)
    await scenario.command("config set indicators.map.enabled false")
    #expect(
      scenario.indicator.shown.last?.settings == Config.Indicators(map: .init(isEnabled: false)))
    await scenario.command("config set apps.App.icon terminal")
    await scenario.grantPermission()
    #expect(
      scenario.indicator.shown.last?.apps.values.map(\.icon)
        == [.symbol("terminal"), .symbol("terminal")])
  }

  @Test func theSnapshotHoldsEachTiledWindowsApp() async {
    let scenario = await scenario()
    let expected = Dictionary(
      uniqueKeysWithValues: scenario.windowSystem.windows.map {
        (
          $0.id,
          IndicatorSnapshot.App(processID: $0.processID, name: $0.appName, bundleID: $0.bundleID)
        )
      })
    #expect(scenario.indicator.shown.last?.apps == expected)
  }

  @Test func aFloatedWindowIsInTheSnapshotWhereItIsAndFollowsItsMoves() async throws {
    let scenario = await scenario()
    await scenario.focus(2)
    await scenario.command("window float on")
    let floated = try #require(scenario.windowSystem.frame(of: 2))
    var last = scenario.indicator.shown.last
    #expect(last?.displayArea == FakeDisplays.main.visibleFrame)
    #expect(last?.floatingFrames == [WindowID(2): floated])
    #expect(last?.apps[WindowID(2)] != nil)

    let moved = CGRect(x: 400, y: 300, width: 500, height: 400)
    await scenario.moveByHand(2, to: moved)
    last = scenario.indicator.shown.last
    #expect(last?.floatingFrames == [WindowID(2): moved])
  }

  @Test func inTheFloatLayoutEveryWindowIsInTheSnapshotWhereItIs() async throws {
    let scenario = await scenario()
    await scenario.command("layout set float")
    let moved = CGRect(x: 400, y: 300, width: 500, height: 400)
    await scenario.moveByHand(1, to: moved)
    let frames = scenario.indicator.shown.last?.floatingFrames
    #expect(frames?[WindowID(1)] == moved)
    #expect(frames?[WindowID(2)] == scenario.windowSystem.frame(of: 2))
  }

  @Test func aFloatingWindowOnAParkedWorkspaceIsWhereItComesBack() async throws {
    let scenario = await scenario()
    await scenario.focus(2)
    await scenario.command("window float on")
    let moved = CGRect(x: 400, y: 300, width: 500, height: 400)
    await scenario.moveByHand(2, to: moved)
    await scenario.command("workspace focus 2")
    #expect(scenario.indicator.shown.last?.floatingFrames == [WindowID(2): moved])
  }

  /// The app reports its floating window at each step of the slide that brings it back, and the
  /// focus changes on the way, which updates the snapshot too; the map keeps the window where it
  /// lands.
  @Test func aSlideDoesNotMoveAFloatingWindowInTheSnapshot() async throws {
    let scenario = await Scenario(
      workspaces: [1: [1, 2], 2: [3]], animates: true, slide: .milliseconds(48),
      frameInterval: .milliseconds(16))
    await scenario.focus(2)
    await scenario.command("window float on")
    let resting = try #require(scenario.windowSystem.frame(of: 2))
    await scenario.command("workspace focus 2")
    let before = scenario.indicator.shown.count

    await scenario.start("workspace focus 1")
    for focused in [WindowID(2), WindowID(1)] {
      await scenario.wait(.milliseconds(16))
      let window = try #require(scenario.windowSystem.windows.first { $0.id == WindowID(2) })
      scenario.windowSystem.send(.updated(window))
      scenario.windowSystem.send(.focused(focused))
    }
    await scenario.runUntilQuiet()

    let during = scenario.indicator.shown.dropFirst(before)
    #expect(!during.isEmpty)
    #expect(during.allSatisfy { $0.floatingFrames[WindowID(2)] == resting })
  }

  /// A swap slides the tiled windows only: a floating window moved since its workspace came
  /// back stays where it is, not where it was when the workspace left.
  @Test func aSwapKeepsAFloatingWindowWhereItIs() async throws {
    let scenario = await Scenario(
      workspaces: [1: [1, 2, 3]], animates: true, slide: .milliseconds(48),
      frameInterval: .milliseconds(16))
    await scenario.focus(3)
    await scenario.command("window float on")
    await scenario.command("workspace focus 2")
    await scenario.command("workspace focus 1")
    let moved = CGRect(x: 400, y: 300, width: 500, height: 400)
    await scenario.moveByHand(3, to: moved)
    await scenario.focus(1)
    let before = scenario.indicator.shown.count

    await scenario.start("window swap next")
    await scenario.wait(.milliseconds(16))
    scenario.windowSystem.send(.focused(WindowID(2)))
    await scenario.runUntilQuiet()

    let during = scenario.indicator.shown.dropFirst(before)
    #expect(!during.isEmpty)
    #expect(during.allSatisfy { $0.floatingFrames[WindowID(3)] == moved })
  }

  @Test func withAFloatingWindowTheSnapshotHoldsTheStackingOrder() async {
    let scenario = await scenario()
    #expect(scenario.indicator.shown.last?.stackingOrder == [])
    scenario.stacking.front = [1]
    await scenario.focus(2)
    await scenario.command("window float on")
    #expect(scenario.indicator.shown.last?.stackingOrder == [WindowID(1), WindowID(2)])
  }

  /// A move doesn't restack the windows; a focus does, as a click raises the window it focuses.
  @Test func aMoveKeepsTheStackingOrderAndAFocusReadsItAgain() async {
    let scenario = await scenario()
    scenario.stacking.front = [1]
    await scenario.focus(2)
    await scenario.command("window float on")
    scenario.stacking.front = [2]
    await scenario.moveByHand(2, to: CGRect(x: 400, y: 300, width: 500, height: 400))
    #expect(scenario.indicator.shown.last?.stackingOrder == [WindowID(1), WindowID(2)])
    await scenario.focus(1)
    #expect(scenario.indicator.shown.last?.stackingOrder == [WindowID(2), WindowID(1)])
  }

  @Test func aTiledWindowsMoveIsNotShown() async {
    let scenario = await scenario()
    let count = scenario.indicator.shown.count
    await scenario.moveByHand(1, to: CGRect(x: 400, y: 300, width: 500, height: 400))
    #expect(scenario.indicator.shown.count == count)
  }

  @Test func theSnapshotHoldsTheIconTheConfigFileSetsForAnApp() async {
    let scenario = await scenario(
      config: Config(apps: ["app": Config.App(icon: .symbol("terminal"))]))
    #expect(
      scenario.indicator.shown.last?.apps.values.map(\.icon)
        == [.symbol("terminal"), .symbol("terminal")])
  }

  @Test func itShowsTheFocusedDisplaysRowAndFollowsFocusToTheExternalDisplay() async {
    let scenario = await Scenario(
      displays: [FakeDisplays.main, FakeDisplays.secondary], workspaces: [1: [1, 2], 5: [3]])

    await scenario.focus(3)
    var last = scenario.indicator.shown.last
    #expect(last?.row.numbers == [5, 6, 7, 8])
    #expect(last?.row.current.windows == [WindowID(3)])

    await scenario.focus(1)
    last = scenario.indicator.shown.last
    #expect(last?.row.numbers == [1, 2, 3, 4])
  }
}
