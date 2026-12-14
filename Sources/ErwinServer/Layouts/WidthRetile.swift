/// The retile after a window took another width than it was asked for. It runs once the
/// placements under way are done, never inside one (the start of a slide places windows before
/// the slide runs), and waits while a slide, a swipe or a drag moves the windows.
@MainActor
final class WidthRetile {
  private let wait: Debounce
  /// A window took another width, and its workspace isn't retiled for it yet.
  private(set) var isDue = false

  init(clock: any Clock<Duration>) {
    wait = Debounce(clock: clock)
  }

  /// Runs `retile` once the current work is done; `retile` checks that nothing moves the windows.
  func schedule(_ retile: @escaping @MainActor () -> Void) {
    isDue = true
    wait.restart(after: .zero, then: retile)
  }

  func done() {
    isDue = false
  }
}
