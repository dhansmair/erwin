import ErwinRuntime

/// Asks macOS for the Screen Recording permission once the overview has closed, and brings its
/// prompt in front. Asked while the overview is shown, the prompt opened under its panel, and the
/// focus handed back to the current workspace as it closed covered it: nobody saw it.
@MainActor
final class PermissionPrompt {
  private static let log = ErwinLog(category: "indicator")
  /// How often, and how many times, to look for the prompt after asking: it takes a moment to
  /// open, and the focus handed back as the overview closed must be in first.
  private static let interval = Duration.milliseconds(100)
  private static let attempts = 10

  private let ask: () -> Void
  private let raiser: any PromptRaising
  private let sleep: @MainActor (Duration) async throws -> Void
  private var isRequested = false
  private var raising: Task<Void, Never>?

  init(
    ask: @escaping () -> Void, raiser: any PromptRaising,
    sleep: @escaping @MainActor (Duration) async throws -> Void = {
      try await Task.sleep(for: $0)
    }
  ) {
    self.ask = ask
    self.raiser = raiser
    self.sleep = sleep
  }

  /// The overview asks for the permission; macOS is asked when it has closed.
  func request() {
    isRequested = true
  }

  func overviewClosed() {
    guard isRequested else { return }
    isRequested = false
    ask()
    raising?.cancel()
    raising = Task { [weak self] in
      for _ in 0..<Self.attempts {
        guard let self else { return }
        do { try await sleep(Self.interval) } catch { return }
        if raiser.raisePrompt() {
          Self.log.info("permission prompt raised")
          return
        }
      }
      Self.log.info("permission prompt raising skipped - none came up")
    }
  }
}
