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
  /// The most cards on one line before a display's row wraps onto another; 0 never wraps. The
  /// vertical axis has one column whatever it is.
  package var wrapAt: Int
  /// The workspaces lie one above the other on the vertical axis, so the cards make a column.
  package var axis: WorkspaceAxis
  /// How many cards the column shows on the vertical axis; past that, it scrolls.
  package var columnLength: Int
  /// What the workspaces that have a name are called, by number.
  package var names: [Int: String]

  /// How far a fan of windows on top of each other reaches past its card on every side, in
  /// points: further up and down than across, so the fan runs steeper than the card's diagonal.
  package static let overshoot = CGSize(width: 7, height: 14)
  /// The space below a card that its workspace's label takes, in points, below the overshoot.
  package static let labelRoom = 30.0 + overshoot.height
  /// The side margin with room for a two-digit number, and the widest a long name makes it.
  package static let sideMarginRange = 70.0...160.0
  /// How far in from the ends of its reach a strip's windows fade out, in points: there is more
  /// that way.
  package static let reachFade = 70.0
  /// How much of the card past either end of a column that scrolls shows, in points: there is
  /// more that way.
  package static let peek = 24.0
  /// The height of a workspace's label.
  private static let labelHeight = 20.0
  /// The space between a label in the side margin and either end of the margin.
  private static let labelInset = 16.0

  package init(
    shrink: Double = 0.85, spread: Double = 1.1, blur: Double = 2,
    pictures: OverviewPictures = .still, duration: Duration = .milliseconds(300),
    margin: Double = 56, spacing: Double = 36,
    heightShare: Double = 0.62, wrapAt: Int = 4,
    axis: WorkspaceAxis = .horizontal, columnLength: Int = 3, names: [Int: String] = [:]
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
    self.axis = axis
    self.columnLength = columnLength
    self.names = names
  }

  package func label(ofWorkspace number: Int) -> String {
    names[number] ?? "\(number)"
  }

  /// The space a column leaves at either side of the display, in points: no strip reaches into
  /// it, and the left one holds the workspaces' labels, so it grows with the longest name.
  package var sideMargin: Double {
    let widest = names.values.map(Self.estimatedWidth).max() ?? 0
    return (widest + 2 * Self.labelInset).clamped(to: Self.sideMarginRange)
  }

  /// About how wide `label` is drawn: ErwinCore can't measure a font.
  private static func estimatedWidth(of label: String) -> Double {
    label.reduce(0) { $0 + ($1.isASCII ? 10 : 22) }
  }

  /// Where the label of the workspace whose card is drawn at `card` goes: below it, or on the
  /// vertical axis in the margin left of `reach` (`OverviewLayout.reach`, as drawn), the farthest
  /// a strip's windows reach beside a card, centred on the card's height.
  package func labelFrame(of card: CGRect, reach: CGFloat = 0) -> CGRect {
    switch axis {
    case .horizontal:
      CGRect(
        x: card.minX, y: card.maxY + Self.labelRoom - Self.labelHeight, width: card.width,
        height: Self.labelHeight)
    case .vertical:
      CGRect(
        x: card.minX - reach - Self.overshoot.width - sideMargin + Self.labelInset,
        y: card.midY - Self.labelHeight / 2, width: sideMargin - 2 * Self.labelInset,
        height: Self.labelHeight)
    }
  }
}
