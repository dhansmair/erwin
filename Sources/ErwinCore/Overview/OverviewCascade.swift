import CoreGraphics

/// Where each window of a card rests once the overview is shown. Windows on top of each other (a
/// workspace in the full layout, a pile of floating windows) fan out up and to the right across
/// the space they share, out to the card's edges where they nearly reach them and a little past
/// them, steeper than the card's diagonal, the front one at the bottom left, so as much as can be
/// of each one behind shows (its title bar, tabs, toolbar first); every other window is loosened
/// (`OverviewLayout`).
package struct OverviewCascade {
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

  package let layout: OverviewLayout

  package init(layout: OverviewLayout) {
    self.layout = layout
  }

  /// `miniatures` are a card's windows from the back to the front; the result is in their order.
  /// `reachesOut`: the card's workspace has a view, whose windows out of view lie beside it.
  package func restingFrames(
    of miniatures: [CGRect], in card: CGRect, reachesOut: Bool = false
  ) -> [CGRect] {
    var frames = miniatures
    for group in piles(of: miniatures, in: card) {
      guard group.count > 1 else {
        let miniature = miniatures[group[0]]
        frames[group[0]] =
          reachesOut
          ? layout.loosenedAcrossInPlace(miniature, in: card)
          : layout.loosened(miniature, in: card)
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

  /// `pile` within `card`, taken out to the card's edges it nearly reaches, then past them on
  /// every side by `OverviewStyle.overshoot`: the front window overshoots at the bottom left as
  /// far as the back one at the top right.
  static func space(of pile: CGRect, in card: CGRect) -> CGRect {
    let reachX = card.width * reaching
    let reachY = card.height * reaching
    let minX = pile.minX - card.minX < reachX ? card.minX : min(pile.minX, card.maxX)
    let maxX = card.maxX - pile.maxX < reachX ? card.maxX : max(pile.maxX, card.minX)
    let minY = pile.minY - card.minY < reachY ? card.minY : min(pile.minY, card.maxY)
    let maxY = card.maxY - pile.maxY < reachY ? card.maxY : max(pile.maxY, card.minY)
    return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY).insetBy(
      dx: -OverviewStyle.overshoot.width, dy: -OverviewStyle.overshoot.height)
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
  /// front; a window on its own is a pile of one. A window joins a pile when it is on top of any
  /// window in it, so a chain of small offsets is one pile whatever the windows' order.
  private func piles(of miniatures: [CGRect], in card: CGRect) -> [[Int]] {
    let tolerance = CGSize(width: card.width * Self.matching, height: card.height * Self.matching)
    var piled = Set<Int>()
    var piles: [[Int]] = []
    for start in miniatures.indices where !piled.contains(start) {
      var pile = [start]
      piled.insert(start)
      var next = 0
      while next < pile.count {
        let member = miniatures[pile[next]]
        next += 1
        for other in miniatures.indices where !piled.contains(other) {
          guard Self.areOnTop(member, miniatures[other], within: tolerance) else { continue }
          pile.append(other)
          piled.insert(other)
        }
      }
      piles.append(pile.sorted())
    }
    return piles
  }

  private static func areOnTop(_ one: CGRect, _ other: CGRect, within tolerance: CGSize) -> Bool {
    abs(one.minX - other.minX) <= tolerance.width && abs(one.maxX - other.maxX) <= tolerance.width
      && abs(one.minY - other.minY) <= tolerance.height
      && abs(one.maxY - other.maxY) <= tolerance.height
  }
}
