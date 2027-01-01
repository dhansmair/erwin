import AppKit
import ErwinCore

/// One workspace's card in the overview: `holder` carries the zoom and a column's scroll, `lift`
/// grows while the card is selected and holds the windows, and `label` is the workspace's
/// name or number, in the view's own coordinates (origin at the bottom left), where text isn't
/// drawn upside down.
@MainActor
final class OverviewCardLayers {
  private static let labelSize: CGFloat = 15

  let card: OverviewScene.Card
  let holder = CALayer()
  let lift = CALayer()
  let label = CATextLayer()
  let windows: [OverviewWindowLayer]
  /// The card in the overview's root coordinates, where it is on the display.
  private let frame: CGRect
  /// How long a point on the display is in the card.
  private let cardScale: CGFloat
  /// How far the windows are moved across from where the scene has them, in the card's points:
  /// a swipe has scrolled the card's view since the overview opened.
  private var shift: CGFloat = 0

  init(
    _ card: OverviewScene.Card, on display: CGRect, opening: OverviewOpening,
    alignment: CATextLayerAlignmentMode, scale: CGFloat
  ) {
    self.card = card
    frame = card.frame.offsetBy(dx: -display.minX, dy: -display.minY)
    cardScale = display.width > 0 ? card.frame.width / display.width : 0
    windows = card.windows.map { window in
      OverviewWindowLayer(window, in: card.frame, content: opening.content(of: window.id))
    }
    holder.frame = frame
    holder.mask = Self.mask(reaching: card.reach, from: card.frame)
    lift.frame = CGRect(origin: .zero, size: frame.size)
    holder.addSublayer(lift)
    for window in windows { lift.addSublayer(window.layer) }
    // Not an attributed string: the layer draws the "…" in its own font, 36 points unless set,
    // which pushes a shortened label out of its frame.
    label.string = card.label
    label.font = NSFont.systemFont(ofSize: Self.labelSize, weight: .semibold)
    label.fontSize = Self.labelSize
    label.foregroundColor = NSColor.white.cgColor
    label.alignmentMode = alignment
    label.truncationMode = .end
    label.contentsScale = scale
  }

  /// Fades the windows of a card that reaches past its frame out towards the ends of the reach,
  /// its fans' overshoot included, never within the card itself; nil for a card whose windows
  /// stay within it. It cuts only across: up and down it leaves room for the card to lift.
  private static func mask(reaching reach: CGRect, from frame: CGRect) -> CALayer? {
    guard reach != frame else { return nil }
    let overshoot = OverviewStyle.overshoot.width
    let mask = CAGradientLayer()
    mask.frame = reach.offsetBy(dx: -frame.minX, dy: -frame.minY).insetBy(
      dx: -overshoot, dy: -frame.height)
    mask.startPoint = CGPoint(x: 0, y: 0.5)
    mask.endPoint = CGPoint(x: 1, y: 0.5)
    mask.colors = [NSColor.clear, .black, .black, .clear].map(\.cgColor)
    let beside = frame.minX - reach.minX + overshoot
    let fade = min(OverviewStyle.reachFade, beside) / mask.frame.width
    mask.locations = [0, fade, 1 - fade, 1].map { NSNumber(value: $0) }
    return mask
  }

  /// The card drawn at `drawn`, in root's coordinates, its label at `labelFrame`, in the view's;
  /// gliding there along with the border, or at once.
  func place(at drawn: CGRect, label labelFrame: CGRect, isGliding: Bool) {
    CATransaction.begin()
    CATransaction.setDisableActions(!isGliding)
    CATransaction.setAnimationDuration(OverviewHighlightLayer.glide)
    holder.transform = CATransform3D(moving: frame, to: drawn)
    label.frame = labelFrame
    CATransaction.commit()
  }

  /// The windows show the card's view at `offset`, in points from the first view
  /// (`Workspace.View.offset`), as `zoom` has them at `progress`: at once following a swipe, or
  /// gliding there as the border does.
  func showView(at offset: CGFloat, zoom: OverviewZoom, progress: Double, isGliding: Bool) {
    shift = (card.viewOffset - offset) * cardScale
    CATransaction.begin()
    CATransaction.setDisableActions(!isGliding)
    CATransaction.setAnimationDuration(OverviewHighlightLayer.glide)
    placeWindows(zoom, at: progress)
    CATransaction.commit()
  }

  /// Each window between where it is on the display and where it rests, as `zoom` has it at
  /// `progress`, and the label shown as far.
  func placeWindows(_ zoom: OverviewZoom, at progress: Double) {
    for drawnWindow in windows {
      let window = drawnWindow.window
      drawnWindow.layer.transform = CATransform3D(
        moving: window.miniature,
        to: zoom.frame(of: window, at: progress).offsetBy(dx: shift, dy: 0))
    }
    label.opacity = Float(progress.clamped(to: 0...1))
  }
}
