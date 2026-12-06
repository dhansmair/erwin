import CoreGraphics

/// How the overview lays out and draws its cards, as the domain takes it from `[overview]` and
/// `animations.overview` (the config converts, as it does for `LayoutGaps`).
package struct OverviewStyle: Equatable, Sendable {
  /// The share of its size each window keeps in a card, shrunk around its own centre.
  package var shrink: Double
  /// How far each window moves away from its card's centre: 1 leaves it where it is.
  package var spread: Double
  /// The blur on the wallpaper behind the cards, in points; 0 leaves it sharp.
  package var blur: Double
  package var pictures: OverviewPictures
  /// How long opening and closing take.
  package var duration: Duration
  /// The space beside the row of cards, in points.
  package var margin: Double
  /// The space between two cards on a line, in points; lines stand that, `labelRoom` and `overshoot` apart.
  package var spacing: Double
  /// The largest share of the display's height a card may take.
  package var heightShare: Double
  /// The most cards on one line before a display's row wraps onto another; 0 never wraps.
  package var wrapAt: Int

  /// How far a fan of windows on top of each other reaches past its card on every side, in
  /// points: further up and down than across, so the fan runs steeper than the card's diagonal.
  package static let overshoot = CGSize(width: 7, height: 14)
  /// The space below a card that its workspace's number takes, in points, below the overshoot.
  package static let labelRoom = 30.0 + overshoot.height

  package init(
    shrink: Double = 0.85, spread: Double = 1.1, blur: Double = 2,
    pictures: OverviewPictures = .still, duration: Duration = .milliseconds(300),
    margin: Double = 56, spacing: Double = 36,
    heightShare: Double = 0.62, wrapAt: Int = 4
  ) {
    self.shrink = shrink
    self.spread = spread
    self.blur = blur
    self.pictures = pictures
    self.duration = duration
    self.margin = margin
    self.spacing = spacing
    self.heightShare = heightShare
    self.wrapAt = wrapAt
  }
}
