import CoreGraphics

/// Where each window of a card rests once the overview is shown. Windows on top of each other (a
/// workspace in the full layout, a pile of floating windows) fan out up and to the right across
/// the space they share, out to the card's edges where they nearly reach them and a little past
/// its top and right, the front one at the bottom left, so as much as can be of each one behind
/// shows (its title bar, tabs, toolbar first); every other window is loosened (`OverviewLayout`).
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
  /// A pile's space reaches out to an edge of the card closer than this share of the card's width
  /// or height: the menu bar, the Dock and the gaps leave a margin the fan can take.
  static let reaching = 0.1
  /// How far a pile's space reaches past the card's top and right, as a share of the card's
  /// height: the back window overshoots a little, into the space between the cards, so each
  /// window is larger.
  static let overshoot = 0.05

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
      let pile = group.map { miniatures[$0] }.reduce(miniatures[group[0]]) { $0.union($1) }
      let space = Self.space(of: pile, in: card)
      let fanned = Self.cascade(group.map { miniatures[$0] }, across: space)
      for (frame, index) in zip(fanned, group) {
        frames[index] = frame
      }
    }
    return frames
  }

  /// `pile` within `card`, taken out to the card's edges it nearly reaches, then a little past
  /// the card's top and right.
  static func space(of pile: CGRect, in card: CGRect) -> CGRect {
    let reachX = card.width * reaching
    let reachY = card.height * reaching
    let minX = pile.minX - card.minX < reachX ? card.minX : min(pile.minX, card.maxX)
    let maxX = card.maxX - pile.maxX < reachX ? card.maxX : max(pile.maxX, card.minX)
    let minY = pile.minY - card.minY < reachY ? card.minY : min(pile.minY, card.maxY)
    let maxY = card.maxY - pile.maxY < reachY ? card.maxY : max(pile.maxY, card.minY)
    let beyondY = card.height * overshoot
    let beyondX = card.height > 0 ? beyondY * card.width / card.height : 0
    return CGRect(
      x: minX, y: minY - beyondY, width: maxX - minX + beyondX, height: maxY - minY + beyondY)
  }

  /// `windows`, from the back to the front, fanned across `space`: the front one at its bottom
  /// left, the back one at its top right, the others evenly between. Each keeps its shape, as
  /// large as fits the same share of the space.
  static func cascade(_ windows: [CGRect], across space: CGRect) -> [CGRect] {
    let behind = CGFloat(windows.count - 1)
    let wantedStrip = max(strip, space.height > 0 ? leastStrip / space.height : 0)
    let scale = (1 - behind * wantedStrip).clamped(to: scales)
    let room = CGSize(width: space.width * scale, height: space.height * scale)
    return windows.enumerated().map { index, window in
      let fit =
        window.width > 0 && window.height > 0
        ? min(room.width / window.width, room.height / window.height) : 0
      let width = window.width * fit
      let height = window.height * fit
      let share = behind > 0 ? CGFloat(windows.count - 1 - index) / behind : 0
      return CGRect(
        x: space.minX + share * (space.width - width),
        y: space.maxY - height - share * (space.height - height), width: width, height: height)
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
