import CoreGraphics

extension OverviewScene.Row {
  /// What the current workspace's highlight goes around: the card at `position` along the row, in
  /// cards, or between the two it is between (1.5 is halfway between the second and the third);
  /// without a position, the current card. The row goes round: past the last card comes the
  /// first. Between two cards on a line it glides; from the end of a line, or the last card, it
  /// slides on past it (down, in a column), fading out, and fades in sliding in at the next card.
  /// Nil for no cards.
  package func highlight(at position: Double?) -> OverviewHighlight? {
    guard !cards.isEmpty else { return nil }
    let position = position ?? Double(currentIndex)
    let (first, share) = place(of: position)
    let second = (first + 1) % cards.count
    guard share > 0, second != first else { return OverviewHighlight(frame: cards[first].frame) }
    guard isBreak(after: first) else {
      return OverviewHighlight(
        frame: cards[first].frame.interpolated(to: cards[second].frame, by: CGFloat(share)))
    }
    return share < 0.5
      ? slid(cards[first].frame, by: share) : slid(cards[second].frame, by: share - 1)
  }

  /// How the highlight goes from `position` (where a swipe left it, or a card) to the card at
  /// `target`, the current one if nil. Along a line it glides, unless a swipe took it round past
  /// an end.
  package func highlightMove(from position: Double, to target: Int? = nil) -> OverviewHighlightMove
  {
    guard cards.count > 1 else { return .glide }
    let (first, share) = place(of: position)
    let from = share < 0.5 ? first : (first + 1) % cards.count
    let current = target ?? currentIndex
    if from == current { return .glide }
    let hasGoneRound = !(0...Double(cards.count - 1)).contains(position)
    if !hasGoneRound, line(of: from) == line(of: current) { return .glide }
    if current == (from + 1) % cards.count, isBreak(after: from) {
      return .hop(
        leaving: slid(cards[from].frame, by: 0.5),
        arriving: slid(cards[current].frame, by: -0.5))
    }
    if from == (current + 1) % cards.count, isBreak(after: current) {
      return .hop(
        leaving: slid(cards[from].frame, by: -0.5),
        arriving: slid(cards[current].frame, by: 0.5))
    }
    if line(of: from) == line(of: current) { return .glide }
    return .hop(
      leaving: OverviewHighlight(frame: cards[from].frame, opacity: 0),
      arriving: OverviewHighlight(frame: cards[current].frame, opacity: 0))
  }

  package var currentIndex: Int {
    cards.firstIndex(where: \.isCurrent) ?? 0
  }

  /// The card at or before `position`, taken round the row, and the share of the way to the next.
  private func place(of position: Double) -> (card: Int, share: Double) {
    let count = Double(cards.count)
    let wrapped = position - (position / count).rounded(.down) * count
    let card = Int(wrapped.rounded(.down))
    return (card % cards.count, wrapped - Double(card))
  }

  /// Whether the card after `index` is on another line, or the first after the last.
  private func isBreak(after index: Int) -> Bool {
    index == cards.count - 1 || line(of: index) != line(of: index + 1)
  }

  private func line(of index: Int) -> Int? {
    lines.firstIndex { $0.contains(index) }
  }

  /// `frame` slid along its line by `share` of its width, or down its column by `share` of its
  /// height, fading out as it goes: gone halfway.
  private func slid(_ frame: CGRect, by share: Double) -> OverviewHighlight {
    let offset =
      switch axis {
      case .horizontal: CGSize(width: frame.width * CGFloat(share), height: 0)
      case .vertical: CGSize(width: 0, height: frame.height * CGFloat(share))
      }
    return OverviewHighlight(
      frame: frame.offsetBy(dx: offset.width, dy: offset.height),
      opacity: max(0, 1 - 2 * abs(share)))
  }
}
