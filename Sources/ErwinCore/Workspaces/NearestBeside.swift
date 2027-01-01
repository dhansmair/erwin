import CoreGraphics

/// The nearest window on one side of another, by where they are: in the nearest column, the one
/// whose middle is nearest in height. Of two as near it is the one last used.
struct NearestBeside {
  let window: WindowID?

  init(
    _ side: Side, of windowID: WindowID, among placements: [Placement], used: [WindowID]
  ) {
    guard let own = placements.first(where: { $0.id == windowID })?.frame else {
      window = nil
      return
    }
    let beside = placements.filter { $0.id != windowID && Self.lies($0.frame, side, of: own) }
    let gaps = beside.map { Self.gap(from: own, to: $0.frame, side) }
    guard let nearest = gaps.min() else {
      window = nil
      return
    }
    let column = zip(beside, gaps).filter { $1 <= nearest + Self.tolerance }.map { $0.0 }
    let distances = column.map { abs($0.frame.midY - own.midY) }
    let least = distances.min() ?? 0
    let candidates = zip(column, distances).filter { $1 <= least + Self.tolerance }.map { $0.0.id }
    window = used.first(where: candidates.contains) ?? candidates.first
  }

  /// Frames are rounded to whole points, so equal ones can differ by one.
  private static let tolerance: CGFloat = 1

  /// With both edges further to that side, so windows that overlap still have a left and a right.
  private static func lies(_ frame: CGRect, _ side: Side, of own: CGRect) -> Bool {
    switch side {
    case .left: frame.minX < own.minX - tolerance && frame.maxX < own.maxX - tolerance
    case .right: frame.minX > own.minX + tolerance && frame.maxX > own.maxX + tolerance
    }
  }

  private static func gap(from own: CGRect, to frame: CGRect, _ side: Side) -> CGFloat {
    max(0, side == .left ? own.minX - frame.maxX : frame.minX - own.maxX)
  }
}
