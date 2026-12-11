extension Track {
  /// How a window speeds up and slows down along its track.
  package enum Pace: Equatable, Sendable {
    /// Slow at both ends: the windows of a slide, moving together like one page.
    case easeInOut
    /// Fast at the start, settling at the end: a window carried over the page, landing softly
    /// in its slot.
    case easeOut

    package func eased(_ progress: Double) -> Double {
      switch self {
      case .easeInOut: Easing.easeInOut(progress)
      case .easeOut: Easing.easeOut(progress)
      }
    }
  }
}
