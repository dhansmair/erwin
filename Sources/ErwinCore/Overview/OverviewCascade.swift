import CoreGraphics

/// Where each window of a card rests once the overview is shown. Windows on top of each other (a
/// workspace in the full layout, a pile of floating windows) fan out up and to the right across
/// the space they share, the front one at its bottom left, so the top strip of each one behind
/// (its title bar, tabs, toolbar) shows; every other window is loosened (`OverviewLayout`).
package struct OverviewCascade: Equatable, Sendable {
  /// How far apart two windows' edges may be, as a share of the card's width and height, and
  /// still count as on top of each other.
  static let matching = 0.03
  /// The share of the space's height each window behind shows of itself, where `scales` allows.
  static let strip = 0.1
  /// Each window behind shows at least this much of itself, in points of the card, where `scales`
  /// allows: a title bar's height in a card on a wrapped row.
  static let leastStrip = 8.0
  /// The share of the space each window of a cascade takes: no more, so two windows still show
  /// the one behind; no less, so many windows stay large enough to recognise.
  static let scales = 0.5...0.85

  package let layout: OverviewLayout

  package init(layout: OverviewLayout) {
    self.layout = layout
  }

  /// `miniatures` are a card's windows from the back to the front; the result is in their order.
  package func restingFrames(of miniatures: [CGRect], in card: CGRect) -> [CGRect] {
    var frames = miniatures
    for group in piles(of: miniatures, in: card) {
      guard group.count > 1 else {
        frames[group[0]] = layout.loosened(miniatures[group[0]], in: card)
        continue
      }
      let space = group.map { miniatures[$0] }.reduce(miniatures[group[0]]) { $0.union($1) }
      for (frame, index) in zip(Self.cascade(count: group.count, across: space), group) {
        frames[index] = frame
      }
    }
    return frames
  }

  /// `count` frames from the back to the front, each the same share of `space`, the back one at
  /// its top right and the front one at its bottom left, the others evenly between.
  static func cascade(count: Int, across space: CGRect) -> [CGRect] {
    let behind = CGFloat(count - 1)
    let wantedStrip = max(strip, space.height > 0 ? leastStrip / space.height : 0)
    let scale = (1 - behind * wantedStrip).clamped(to: scales)
    let width = space.width * scale
    let height = space.height * scale
    let stepX = (space.width - width) / behind
    let stepY = (space.height - height) / behind
    return (0..<count).map { index in
      let fromFront = CGFloat(count - 1 - index)
      return CGRect(
        x: space.minX + fromFront * stepX, y: space.maxY - height - fromFront * stepY,
        width: width, height: height)
    }
  }

  /// The windows by pile, each the indices of windows on top of each other from the back to the
  /// front; a window on its own is a pile of one.
  private func piles(of miniatures: [CGRect], in card: CGRect) -> [[Int]] {
    let toleranceX = card.width * Self.matching
    let toleranceY = card.height * Self.matching
    var piles: [[Int]] = []
    for (index, miniature) in miniatures.enumerated() {
      let pile = piles.firstIndex { pile in
        let first = miniatures[pile[0]]
        return abs(first.minX - miniature.minX) <= toleranceX
          && abs(first.maxX - miniature.maxX) <= toleranceX
          && abs(first.minY - miniature.minY) <= toleranceY
          && abs(first.maxY - miniature.maxY) <= toleranceY
      }
      if let pile {
        piles[pile].append(index)
      } else {
        piles.append([index])
      }
    }
    return piles
  }
}
