@testable import ErwinPlatform

/// A prompt that comes up after `upAfter` looks, counting them.
@MainActor
final class FakePromptRaising: PromptRaising {
  var upAfter = 1
  private(set) var looks = 0

  func raisePrompt() -> Bool {
    looks += 1
    return looks >= upAfter
  }
}
