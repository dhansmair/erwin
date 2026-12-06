import AppKit
import ErwinCore

/// One window in the overview: a layer at its miniature in its card, with the window's picture
/// placed so the window covers it. A picture taken with its shadow shows the window as macOS
/// draws it, corners and shadow included; one without gets a soft shadow and rounded corners
/// of its own, so windows read as separate. A stream, taken without its shadow, gets one drawn
/// like macOS's, so the zoom's ends still look like the display. An outline is a frosted
/// rounded box at the window's miniature with its app's icon in the middle.
@MainActor
final class OverviewWindowLayer {
  /// A shadow around the window, in points on the display.
  private struct Shadow {
    /// Beside the windows of a picture without theirs.
    static let soft = Shadow(radius: 5, offset: 0, opacity: 0.35, isScaled: false)
    /// Like macOS's around a window, chosen by eye against a picture taken with it.
    static let drawn = Shadow(radius: 20, offset: 8, opacity: 0.4, isScaled: true)
    static let none = Shadow(radius: 0, offset: 0, opacity: 0, isScaled: false)

    let radius: CGFloat
    /// Downward.
    let offset: CGFloat
    let opacity: Float
    /// Shrinks with the window into its card, as macOS's would.
    let isScaled: Bool
  }

  /// How much an outline's box and its edge cover what is behind them: enough that of outlines on
  /// top of each other (a fan, `OverviewCascade`) the front one hides the edges and icons of those
  /// behind it, so which one is in front shows; chosen by eye.
  private static let outlineFill: CGFloat = 0.55
  private static let outlineBorder: CGFloat = 0.7
  /// A window's corners on the display, in points, for a picture without them.
  private static let cornerRadius: CGFloat = 10
  /// How long a picture that comes in late takes to fade in, in seconds.
  private static let lateFade = 0.15
  /// An outline's icon: its share of the miniature's shorter side, and its largest side in points
  /// on the card.
  private static let iconShare: CGFloat = 0.4
  private static let iconLargest: CGFloat = 64

  let window: OverviewScene.Window
  /// At the window's miniature, in its card's coordinates; the zoom transforms it.
  let layer = CALayer()
  private var content: OverviewWindowContent
  private let picture = CALayer()
  /// An outline's app icon, in the middle of `picture`.
  private let icon = CALayer()
  /// The card's, from the display to it.
  private let scale: CGFloat

  init(_ window: OverviewScene.Window, in card: CGRect, content: OverviewWindowContent) {
    self.window = window
    self.content = content
    scale = window.miniature.width / max(window.frame.width, 1)
    layer.frame = window.miniature.offsetBy(dx: -card.minX, dy: -card.minY)
    layer.shadowColor = NSColor.black.cgColor
    picture.contentsGravity = .resize
    picture.minificationFilter = .trilinear
    layer.addSublayer(picture)
    draw(content)
  }

  /// Shows `content` in place of what it showed; coming after nothing, it fades in. A picture,
  /// or the outline of one not taken, that comes after a stream's frame is older than it, and is
  /// dropped.
  func show(_ content: OverviewWindowContent) {
    switch (self.content, content) {
    case (.frame, .picture), (.frame, .outline):
      return
    case (.frame, .frame(let frame)):
      self.content = content
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      picture.contents = frame
      CATransaction.commit()
      return
    default:
      break
    }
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
    if case .outline = content {} else { clearOutline() }
    switch content {
    case .waiting:
      layer.removeAnimation(forKey: "fade")
      layer.opacity = 0
      picture.contents = nil
    case .picture(let shown):
      layer.opacity = 1
      place(shown)
    case .frame(let frame):
      layer.opacity = 1
      picture.contents = frame
      picture.frame = layer.bounds
      outline(cornerRadius: Self.cornerRadius * scale, shadow: .drawn)
    case .outline(let image):
      layer.opacity = 1
      picture.contents = nil
      picture.frame = layer.bounds
      drawOutline(icon: image)
      outline(cornerRadius: Self.cornerRadius * scale, shadow: .soft)
    }
  }

  private func clearOutline() {
    picture.backgroundColor = nil
    picture.borderWidth = 0
    icon.removeFromSuperlayer()
  }

  private func drawOutline(icon image: CGImage?) {
    picture.backgroundColor = NSColor(white: 1, alpha: Self.outlineFill).cgColor
    picture.borderColor = NSColor(white: 1, alpha: Self.outlineBorder).cgColor
    picture.borderWidth = 1
    guard let image else { return }
    let bounds = picture.bounds
    let side = min(min(bounds.width, bounds.height) * Self.iconShare, Self.iconLargest)
    icon.frame = CGRect(
      x: bounds.midX - side / 2, y: bounds.midY - side / 2, width: side, height: side)
    icon.contents = image
    icon.contentsGravity = .resizeAspect
    icon.minificationFilter = .trilinear
    picture.addSublayer(icon)
  }

  private func place(_ shown: WindowPicture) {
    picture.contents = shown.image
    guard shown.hasShadow, shown.window.width > 0 else {
      picture.frame = layer.bounds
      outline(cornerRadius: Self.cornerRadius * scale, shadow: .soft)
      return
    }
    outline(cornerRadius: 0, shadow: .none)
    let fit = layer.bounds.width / shown.window.width
    picture.frame = CGRect(
      x: -shown.window.minX * fit, y: -shown.window.minY * fit,
      width: CGFloat(shown.image.width) * fit, height: CGFloat(shown.image.height) * fit)
  }

  /// The corners and the shadow for a picture without macOS's.
  private func outline(cornerRadius: CGFloat, shadow: Shadow) {
    picture.cornerRadius = cornerRadius
    picture.masksToBounds = cornerRadius > 0
    let size = shadow.isScaled ? scale : 1
    layer.shadowOpacity = shadow.opacity
    layer.shadowRadius = shadow.radius * size
    layer.shadowOffset = CGSize(width: 0, height: shadow.offset * size)
    layer.shadowPath = CGPath(
      roundedRect: layer.bounds, cornerWidth: cornerRadius, cornerHeight: cornerRadius,
      transform: nil)
  }
}
