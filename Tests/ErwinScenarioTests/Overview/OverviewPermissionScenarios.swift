import ErwinConfig
import ErwinCore
import ErwinProtocol
import ErwinTestSupport
import Testing

@testable import ErwinServer

/// Without the Screen Recording permission the overview shows outlines, from a command and from a
/// swipe, and erwind asks for the permission unless `overview.pictures` asks for outlines
/// (`Scenario.overview`).
@Suite("Overview without the permission")
@MainActor
struct OverviewPermissionScenarios {
  private func makeScenario(
    pictures: OverviewPictures, canTakePictures: Bool = false
  ) async -> Scenario {
    var config = Config()
    config.overview.pictures = pictures
    config.gestures.bindings[.overview] = [.swipe3]
    let scenario = await Scenario.overview(config: config)
    scenario.overview.canTakePictures = canTakePictures
    return scenario
  }

  @Test(arguments: [OverviewPictures.live, .still])
  func showingItShowsOutlinesAndAsks(pictures: OverviewPictures) async throws {
    let scenario = await makeScenario(pictures: pictures)

    let response = await scenario.command("overview show")

    #expect(response == .message(OverviewController.withoutPermission))
    #expect(try #require(scenario.overview.shown.last).style.pictures == .outlines)
    #expect(scenario.overview.permissionPrompts == 1)
    #expect(await scenario.command("overview hide") == .message("overview hidden"))
  }

  @Test(arguments: [OverviewPictures.live, .still])
  func aSwipeUpShowsOutlinesAndAsks(pictures: OverviewPictures) async throws {
    let scenario = await makeScenario(pictures: pictures)

    await scenario.swipe(.upward)

    #expect(try #require(scenario.overview.prepared.last).style.pictures == .outlines)
    #expect(scenario.overview.isShown)
    #expect(scenario.overview.permissionPrompts == 1)
  }

  @Test func withOutlinesChosenNeitherAsks() async throws {
    let scenario = await makeScenario(pictures: .outlines)

    #expect(await scenario.command("overview show") == .message("overview shown"))
    await scenario.command("overview hide")
    await scenario.swipe(.upward)

    #expect(try #require(scenario.overview.shown.last).style.pictures == .outlines)
    #expect(try #require(scenario.overview.prepared.last).style.pictures == .outlines)
    #expect(scenario.overview.permissionPrompts == 0)
  }

  @Test func withThePermissionOutlinesCanBeChosen() async throws {
    let scenario = await makeScenario(pictures: .outlines, canTakePictures: true)

    #expect(await scenario.command("overview show") == .message("overview shown"))

    #expect(try #require(scenario.overview.shown.last).style.pictures == .outlines)
    #expect(scenario.overview.permissionPrompts == 0)
  }

  @Test func withThePermissionNothingAsks() async {
    let scenario = await makeScenario(pictures: .still, canTakePictures: true)

    await scenario.command("overview show")
    await scenario.command("overview hide")
    await scenario.swipe(.upward)

    #expect(scenario.overview.permissionPrompts == 0)
  }

  /// The icon on each outline is its app's.
  @Test func eachWindowCarriesItsAppsProcess() async throws {
    let scenario = await makeScenario(pictures: .outlines)

    await scenario.command("overview show")

    let scene = try #require(scenario.overview.shown.last)
    let expected = scene.windows.map { shown in
      scenario.windowSystem.windows.first { $0.id == shown.id }?.processID
    }
    #expect(scene.windows.map(\.processID) == expected)
    #expect(scene.windows.allSatisfy { $0.processID != nil })
  }
}
