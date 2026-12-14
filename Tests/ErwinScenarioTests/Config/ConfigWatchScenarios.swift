import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// A save of the config file applies it without `config reload`.
@Suite("Config file watch")
@MainActor
struct ConfigWatchScenarios {
  private let gaps = Config(gaps: Config.Gaps(inner: 8, outer: 12))

  private func scenario(file: FakeConfigFile? = FakeConfigFile()) async -> Scenario {
    await Scenario(openAtStart: spread([1, 2]), configFile: file)
  }

  private func save(
    _ contents: FakeConfigFile.Contents, to file: FakeConfigFile, in scenario: Scenario
  ) async {
    file.write(contents)
    scenario.harness.configFileWatch.fire()
    await scenario.harness.settle()
  }

  @Test func aSaveAppliesOnceTheFileIsQuiet() async {
    let file = FakeConfigFile()
    let scenario = await scenario(file: file)

    await save(.config(gaps), to: file, in: scenario)
    await scenario.wait(ConfigWatching.delay - .milliseconds(1))
    #expect(scenario.config == Config())
    await scenario.wait(.milliseconds(1))
    #expect(scenario.config == gaps)
  }

  @Test func anotherWriteWaitsAgain() async {
    let file = FakeConfigFile()
    let scenario = await scenario(file: file)

    await save(.config(Config(gaps: Config.Gaps(inner: 2, outer: 2))), to: file, in: scenario)
    await scenario.wait(.milliseconds(100))
    await save(.config(gaps), to: file, in: scenario)
    await scenario.wait(.milliseconds(100))
    #expect(scenario.config == Config())
    await scenario.wait(ConfigWatching.delay)
    #expect(scenario.config == gaps)
  }

  @Test func aSaveWithoutAnEditKeepsWhatConfigSetChanged() async {
    let file = FakeConfigFile(.config(gaps))
    let scenario = await Scenario(openAtStart: spread([1, 2]), config: gaps, configFile: file)
    scenario.harness.manager.configAtStart(.loaded(gaps))
    await scenario.command("config set gaps.inner 20")

    await save(.config(gaps), to: file, in: scenario)
    await scenario.wait(ConfigWatching.delay)
    #expect(scenario.config?.gaps.inner == 20)
    #expect(scenario.harness.manager.configChanges == ["gaps.inner"])
  }

  @Test func aBrokenSavePostsANoticeAndKeepsTheSettings() async {
    let file = FakeConfigFile(.config(gaps))
    let scenario = await Scenario(openAtStart: spread([1, 2]), config: gaps, configFile: file)
    scenario.harness.manager.configAtStart(.loaded(gaps))

    await save(.broken(.invalid("unknown setting 'gap'")), to: file, in: scenario)
    await scenario.wait(ConfigWatching.delay)
    #expect(scenario.config == gaps)
    #expect(scenario.notifier.posted.map(\.key) == [Notice.configKey])
  }

  @Test func aFileMissingForAMomentKeepsTheSettings() async {
    let file = FakeConfigFile(.config(gaps))
    let scenario = await Scenario(openAtStart: spread([1, 2]), config: gaps, configFile: file)
    scenario.harness.manager.configAtStart(.loaded(gaps))
    await scenario.command("config set gaps.inner 20")

    await save(.missing, to: file, in: scenario)
    await scenario.wait(ConfigWatching.delay)
    #expect(scenario.config?.gaps.inner == 20)
  }

  @Test func onlyAConfigFileIsWatched() async {
    #expect(await scenario().harness.configFileWatch.watchedPath == FakeConfigFile.path)
    #expect(await scenario(file: nil).harness.configFileWatch.watchedPath == nil)
  }
}
