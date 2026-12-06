import CoreGraphics

/// A sideways swipe in the overview: the highlight follows the fingers along a display's row of
/// cards, from the current or the selected one, and on release settles on one, which becomes the
/// current workspace (see `Snap`). Fingers moving left move it towards the next workspace, as they bring the next
/// one in outside the overview; `distance` of their travel moves it one card. Unlike outside the
/// overview, it goes round: past the last card comes the first.
package struct OverviewRowSwipe: Equatable, Sendable {
  package let display: DisplayKey
  /// The card the highlight was on when the swipe began.
  package let start: Int
  package let count: Int
  /// Where the highlight is along the row, in cards: 0 is the first, 1.5 halfway between the
  /// second and the third; `count` is the first again, -1 the last.
  package private(set) var position: Double

  package init(display: DisplayKey, start: Int, count: Int) {
    self.display = display
    self.start = start
    self.count = count
    position = Double(start)
  }

  /// The fingers have gone `offset` trackpad widths to the right (negative is left) since the
  /// swipe began.
  package mutating func move(offset: Double, distance: Double) {
    guard distance > 0, count > 0 else { return }
    position = Double(start) - offset / distance
  }

  /// The card it settles on, the fingers lifting at `velocity` trackpad widths a second.
  package func end(velocity: Double, distance: Double) -> Int {
    guard distance > 0, count > 0 else { return start }
    let before = Int(position.rounded(.down))
    let cards = (before - 1...before + 2).map { CGFloat($0) }
    let target = Int(
      Snap.target(
        offset: position, velocity: -velocity / distance, points: cards,
        flickVelocity: SwipeSession.flickVelocity
      ).rounded())
    return (target % count + count) % count
  }
}
