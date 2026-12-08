import ErwinConfig
import ErwinCore
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// A config file that can't be used shows as a notification, since `config reload` from a hotkey
/// prints nowhere.
@Suite("Config notices")
@MainActor
struct ConfigNoticeScenarios {
  private let broken = FakeConfigFile.Contents.broken(.invalid("unknown setting 'gap'"))

  private func scenario(config: Config = Config(), file: FakeConfigFile) async -> Scenario {
    await Scenario(openAtStart: spread([1, 2]), config: config, configFile: file)
  }

  @Test func aReloadOfABrokenFilePostsANotice() async {
    let file = FakeConfigFile()
    let scenario = await scenario(file: file)
    file.write(broken)

    await scenario.command("config reload")
    #expect(
      scenario.notifier.posted == [
        Notice(
          key: "config", title: "Config not loaded",
          body: "\(FakeConfigFile.path): unknown setting 'gap'. The current settings stay.",
          opening: .config)
      ])
  }

  @Test func aReloadThatWorksPostsNothing() async {
    let file = FakeConfigFile()
    let scenario = await scenario(file: file)
    file.write(.config(Config()))

    await scenario.command("config reload")
    #expect(scenario.notifier.posted.isEmpty)
  }

  @Test func reloadingAgainAtOnceDoesntPostAgain() async {
    let file = FakeConfigFile(broken)
    let scenario = await scenario(file: file)

    await scenario.command("config reload")
    await scenario.command("config reload")
    #expect(scenario.notifier.posted.count == 1)
  }

  @Test func reloadingAgainLaterPostsAgain() async {
    let file = FakeConfigFile(broken)
    let scenario = await scenario(file: file)

    await scenario.command("config reload")
    scenario.clock.advance(by: NoticeGate.defaultQuiet)
    await scenario.command("config reload")
    #expect(scenario.notifier.posted.count == 2)
  }

  @Test func notificationsTurnedOffPostNothing() async {
    let file = FakeConfigFile(broken)
    let scenario = await scenario(
      config: Config(notifications: Config.Notifications(enabled: false)), file: file)

    await scenario.command("config reload")
    #expect(scenario.notifier.posted.isEmpty)
  }

  @Test func anotherErrorAtOncePostsItsNotice() async {
    let file = FakeConfigFile(broken)
    let scenario = await scenario(file: file)

    await scenario.command("config reload")
    file.write(.broken(.invalid("unknown setting 'gapz'")))
    await scenario.command("config reload")
    #expect(scenario.notifier.posted.map(\.body).last?.contains("'gapz'") == true)
    #expect(scenario.notifier.posted.count == 2)
  }

  @Test func aReloadThatWorksTakesTheNoticeAway() async {
    let file = FakeConfigFile(broken)
    let scenario = await scenario(file: file)

    await scenario.command("config reload")
    file.write(.config(Config()))
    await scenario.command("config reload")
    #expect(scenario.notifier.withdrawn == ["config"])
  }

  @Test func breakingTheFileAgainAfterAFixPostsAtOnce() async {
    let file = FakeConfigFile(broken)
    let scenario = await scenario(file: file)

    await scenario.command("config reload")
    file.write(.config(Config()))
    await scenario.command("config reload")
    file.write(broken)
    await scenario.command("config reload")
    #expect(scenario.notifier.posted.count == 2)
  }

  @Test func aBrokenFileAtTheStartPostsANotice() async {
    let file = FakeConfigFile(broken)
    let scenario = await scenario(file: file)

    scenario.harness.manager.configAtStart(.broken(.invalid("unknown setting 'gap'")))
    #expect(
      scenario.notifier.posted.map(\.body) == [
        "\(FakeConfigFile.path): unknown setting 'gap'. Using the defaults."
      ])
  }

  @Test func aGoodFileAtTheStartTakesAnEarlierNoticeAway() async {
    let scenario = await scenario(file: FakeConfigFile())

    scenario.harness.manager.configAtStart(.missing)
    #expect(scenario.notifier.posted.isEmpty)
    #expect(scenario.notifier.withdrawn == ["config"])
  }

}
