import AppKit
import ErwinCore

/// One window in the overview: a layer at its miniature in its card, with the window's picture
/// placed so the window covers it. A picture taken with its shadow shows the window as macOS
/// draws it, corners and shadow included; one without gets a soft shadow and rounded corners
/// of its own, so windows read as separate.
@MainActor
final class OverviewWindowLayer {
  /// A window's corners on the display, in points, for a picture without them.
  private static let cornerRadius: CGFloat = 10
  /// How long a picture that comes in late takes to fade in, in seconds.
  private static let lateFade = 0.15

  let window: OverviewScene.Window
  /// At the window's miniature, in its card's coordinates; the zoom transforms it.
  let layer = CALayer()
  private var content: OverviewWindowContent
  private let picture = CALayer()
  /// The card's, from the display to it.
  private let scale: CGFloat

  init(_ window: OverviewScene.Window, in card: CGRect, content: OverviewWindowContent) {
    self.window = window
    self.content = content
    scale = window.miniature.width / max(window.frame.width, 1)
    layer.frame = window.miniature.offsetBy(dx: -card.minX, dy: -card.minY)
    picture.contentsGravity = .resize
    picture.minificationFilter = .trilinear
    layer.addSublayer(picture)
    draw(content)
  }

  /// Shows `content` in place of what it showed; coming after nothing, it fades in.
  func show(_ content: OverviewWindowContent) {
    let wasWaiting = if case .waiting = self.content { true } else { false }
    let shownOpacity = layer.presentation()?.opacity ?? 0
    self.content = content
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    draw(content)
    CATransaction.commit()
    guard wasWaiting else { return }
    let fade = CABasicAnimation(keyPath: "opacity")
    fade.fromValue = shownOpacity
    fade.toValue = layer.opacity
    fade.duration = Self.lateFade
    layer.add(fade, forKey: "fade")
  }

  private func draw(_ content: OverviewWindowContent) {
    switch content {
    case .waiting:
      layer.removeAnimation(forKey: "fade")
      layer.opacity = 0
      picture.contents = nil
    case .picture(let shown):
      layer.opacity = 1
      place(shown)
    }
  }

  private func place(_ shown: WindowPicture) {
    picture.contents = shown.image
    let radius = shown.hasShadow ? 0 : Self.cornerRadius * scale
    picture.cornerRadius = radius
    picture.masksToBounds = radius > 0
    layer.shadowOpacity = radius > 0 ? 0.35 : 0
    layer.shadowColor = NSColor.black.cgColor
    layer.shadowRadius = 5
    layer.shadowOffset = .zero
    layer.shadowPath = CGPath(
      roundedRect: layer.bounds, cornerWidth: radius, cornerHeight: radius, transform: nil)
    guard shown.hasShadow, shown.window.width > 0 else {
      picture.frame = layer.bounds
      return
    }
    let fit = layer.bounds.width / shown.window.width
    picture.frame = CGRect(
      x: -shown.window.minX * fit, y: -shown.window.minY * fit,
      width: CGFloat(shown.image.width) * fit, height: CGFloat(shown.image.height) * fit)
  }
}
