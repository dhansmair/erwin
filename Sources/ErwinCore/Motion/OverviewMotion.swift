/// The overview's progress moving over time from one value to another, between the display as it
/// is (0) and the overview shown (1): opening, closing, or settling after a swipe. A move of the
/// whole way takes `wholeDuration`, a shorter one its share of it (but at least
/// `minimumDuration`), so a close that starts half open takes half as long.
package struct OverviewMotion: Equatable, Sendable {
  /// How the motion speeds up and slows down over its way.
  package enum Curve: Equatable, Sendable {
    /// Slow at both ends: a motion from rest (a command, Esc, a click).
    case easeInOut
    /// Fast at first, slowing to a stop: a motion that goes on from one already moving (a
    /// swipe's settle once the fingers lift), which an ease-in would stall.
    case easeOut
  }

  package let start: Double
  package let end: Double
  package let duration: Duration
  package let curve: Curve
  private let wholeDuration: Duration

  package init(
    from start: Double, to end: Double, wholeDuration: Duration, minimumDuration: Duration = .zero,
    curve: Curve = .easeInOut
  ) {
    self.start = start
    self.end = end
    self.curve = curve
    self.wholeDuration = wholeDuration
    duration = start == end ? .zero : max(wholeDuration * abs(end - start), minimumDuration)
  }

  /// The same move from `progress` instead: from where the drawing is, when it lags behind what
  /// decided the move (the pictures came in after the fingers lifted). It takes at least its share
  /// of the whole way from there, so a drawing far behind doesn't jump to the end.
  package func starting(at progress: Double) -> OverviewMotion {
    let fromThere = progress == end ? .zero : wholeDuration * abs(end - progress)
    return OverviewMotion(
      start: progress, end: end, duration: max(duration, fromThere), curve: curve,
      wholeDuration: wholeDuration)
  }

  private init(
    start: Double, end: Double, duration: Duration, curve: Curve, wholeDuration: Duration
  ) {
    self.start = start
    self.end = end
    self.duration = duration
    self.curve = curve
    self.wholeDuration = wholeDuration
  }

  /// The share of its way the motion has gone after `elapsed`, from 0 to 1, eased.
  package func share(after elapsed: Duration) -> Double {
    guard duration > .zero else { return 1 }
    let time = elapsed / duration
    return switch curve {
    case .easeInOut: Easing.easeInOut(time)
    case .easeOut: Easing.easeOut(time)
    }
  }

  package func progress(after elapsed: Duration) -> Double {
    start + (end - start) * share(after: elapsed)
  }

  package func isFinished(after elapsed: Duration) -> Bool {
    elapsed >= duration
  }
}
