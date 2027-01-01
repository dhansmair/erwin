/// The steps just taken in one direction, which the opposite command takes back one at a time. What
/// is on screen can't tell where a window came from: `A/*B C` and `A *B/C` both grow to `A *B │ C`.
struct StepMemory: Equatable, Sendable {
  /// What a step changes.
  struct Arrangement: Equatable, Sendable {
    let windows: [WindowID]
    let pages: PagesShape
  }

  private var step: LayoutStep?
  /// Before each step, the first one first.
  private var before: [Arrangement] = []
  private var now: Arrangement?

  init() {}

  mutating func record(_ step: LayoutStep, from old: Arrangement, to new: Arrangement) {
    if self.step != step || now != old { before = [] }
    self.step = step
    before.append(old)
    now = new
  }

  /// What `step` leads back to from `current`, or `nil` if it takes none back: nothing was
  /// remembered, or something else changed the windows since.
  mutating func takeBack(_ step: LayoutStep, from current: Arrangement) -> Arrangement? {
    guard self.step == step.opposite, now == current, let earlier = before.popLast() else {
      return nil
    }
    now = earlier
    if before.isEmpty { self = StepMemory() }
    return earlier
  }
}
