import ErwinTestSupport
import Testing

@testable import ErwinPlatform

/// macOS is asked once the overview has closed, and its prompt is brought in front as soon as it
/// is up.
@MainActor
@Suite("PermissionPrompt")
struct PermissionPromptTests {
  @MainActor
  private final class Asks {
    var count = 0
  }

  private let asks = Asks()
  private let raiser = FakePromptRaising()
  private let prompt: PermissionPrompt

  init() {
    prompt = PermissionPrompt(
      ask: { [asks] in asks.count += 1 }, raiser: raiser, sleep: { _ in })
  }

  @Test func itAsksOnlyOnceTheOverviewHasClosed() async {
    prompt.request()
    await settle()
    #expect(asks.count == 0)

    prompt.overviewClosed()
    await settle()

    #expect(asks.count == 1)
    #expect(raiser.looks == 1)
  }

  @Test func aCloseWithoutARequestAsksNothing() async {
    prompt.overviewClosed()
    await settle()

    #expect(asks.count == 0)
    #expect(raiser.looks == 0)
  }

  @Test func itAsksOncePerRequest() async {
    prompt.request()
    prompt.overviewClosed()
    prompt.overviewClosed()
    await settle()

    #expect(asks.count == 1)
  }

  @Test func itLooksForThePromptUntilItIsUp() async {
    raiser.upAfter = 3
    prompt.request()
    prompt.overviewClosed()
    await settle()

    #expect(raiser.looks == 3)
  }

  @Test func itGivesUpWhenNoPromptComes() async {
    raiser.upAfter = 100
    prompt.request()
    prompt.overviewClosed()
    await settle()

    #expect(raiser.looks == 10)
  }
}
