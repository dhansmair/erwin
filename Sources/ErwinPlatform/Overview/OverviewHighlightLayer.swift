import AppKit
import ErwinCore

/// The border around the current workspace's card, in the view's coordinates: drawn at once while
/// a swipe or the zoom moves it, gliding or hopping (`OverviewHighlightMove`) when the current
/// workspace changes.
@MainActor
final class OverviewHighlightLayer {
  /// In points, whatever the zoom.
  private enum Border {
    /// How long it takes to glide to the current workspace, in seconds; a hop takes as long.
    static let glide = 0.18
    static let width: CGFloat = 3
    static let gap: CGFloat = 6
    static let cornerRadius: CGFloat = 12
  }

  /// How long the border takes to glide to the current workspace, in seconds: a column that
  /// scrolls glides along with it.
  static let glide = Border.glide
  let layer = CALayer()
  /// Counts the placements, so the second half of a hop is skipped once another has come.
  private var placements = 0

  init() {
    layer.borderColor = NSColor.controlAccentColor.cgColor
    layer.borderWidth = Border.width
    layer.cornerRadius = Border.cornerRadius
  }

  /// Puts the border around `target`, showing `shown` of it (the overview's progress); with a
  /// `move`, getting there over `Border.glide`. The frames are the cards' as drawn.
  func place(_ target: OverviewHighlight, moving move: OverviewHighlightMove?, shown: Double) {
    placements += 1
    guard case .hop(let leaving, let arriving) = move else {
      draw(target, shown: shown, over: move == nil ? nil : Border.glide)
      return
    }
    let placement = placements
    CATransaction.begin()
    CATransaction.setCompletionBlock { [weak self] in
      MainActor.assumeIsolated {
        guard let self, self.placements == placement else { return }
        self.draw(arriving, shown: shown, over: nil)
        self.draw(target, shown: shown, over: Border.glide / 2)
      }
    }
    draw(leaving, shown: shown, over: Border.glide / 2)
    CATransaction.commit()
  }

  private func draw(_ around: OverviewHighlight, shown: Double, over duration: Double?) {
    CATransaction.begin()
    CATransaction.setDisableActions(duration == nil)
    if let duration { CATransaction.setAnimationDuration(duration) }
    layer.frame = around.frame.insetBy(dx: -Border.gap, dy: -Border.gap)
    layer.opacity = Float(shown.clamped(to: 0...1) * around.opacity)
    CATransaction.commit()
  }
}
