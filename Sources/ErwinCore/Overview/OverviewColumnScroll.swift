import CoreGraphics

/// How far a column of more cards than it shows is moved up, so the card with the border on it is
/// in view: in the middle, unless the column would move past either end. It follows from where
/// the border is alone, so it needs no state of its own: a swipe moves it with the fingers, and
/// going round from the last card to the first takes it back to the top.
package struct OverviewColumnScroll: Equatable, Sendable {
  /// What the column is seen through; nil when every card is in view.
  package let viewport: CGRect?
  /// From one card's top to the next's.
  private let pitch: CGFloat
  private let shown: Int
  private let count: Int

  /// Nothing scrolls.
  package init() {
    self.init(viewport: nil, pitch: 0, shown: 0, count: 0)
  }

  /// `shown` of `count` cards seen through `viewport`, `pitch` from one card's top to the next's.
  init(viewport: CGRect?, pitch: CGFloat, shown: Int, count: Int) {
    self.viewport = viewport
    self.pitch = pitch
    self.shown = shown
    self.count = count
  }

  /// How far the column is moved up with the border at `position` along it, in cards. Past
  /// halfway round from one end to the other the border is drawn at the other end's card, so the
  /// column goes there too, while the border has faded out.
  package func offset(at position: Double) -> CGFloat {
    guard viewport != nil else { return 0 }
    let round = Double(count)
    let drawn = position - ((position + 0.5) / round).rounded(.down) * round
    let first = drawn - Double(shown - 1) / 2
    return CGFloat(first.clamped(to: 0...Double(count - shown))) * pitch
  }

  /// `offset` if the card at `index` is in view there, else as far as with the border on it: the
  /// column closes into a card where it is drawn.
  package func offset(showing index: Int, from offset: CGFloat) -> CGFloat {
    guard pitch > 0 else { return 0 }
    let first = Double(offset / pitch)
    let tolerance = 1e-6
    let isInView =
      Double(index) >= first - tolerance && Double(index) <= first + Double(shown - 1) + tolerance
    return isInView ? offset : self.offset(at: Double(index))
  }
}
