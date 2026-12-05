import AppKit
import ErwinCore

/// One display's row of the overview, drawn in layers: the wallpaper behind, a card per
/// workspace with its windows' pictures, and the workspace numbers below. It opens by zooming out
/// of the current workspace and closes by zooming into a card, so its first and last frames are
/// the display as it is.
final class OverviewView: NSView {
  /// One workspace's layers: `holder` carries the zoom and the shadow, `lift` grows under the
  /// pointer, `clip` rounds the corners and holds the wallpaper and the windows.
  private struct Card {
    let card: OverviewScene.Card
    /// The card in `root`'s coordinates.
    let frame: CGRect
    let holder = CALayer()
    let lift = CALayer()
    let clip = CALayer()
    let label = CATextLayer()
    /// Each window's layer and the transform that loosens it; with no transform the window is
    /// where it is on the display.
    var windows: [(layer: CALayer, loose: CATransform3D)] = []
  }

  private static let cornerRadius: CGFloat = 10
  /// How long a picture that comes in late takes to fade in, in seconds.
  private static let lateFade = 0.15
  private static let ease = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.25, 1)

  /// What a click hits, in Accessibility coordinates.
  var onClick: (CGPoint) -> Void = { _ in }
  let row: OverviewScene.Row
  private let style: OverviewStyle
  /// Holds the cards with its origin at the top left, as Accessibility's coordinates have it.
  private let root = CALayer()
  private let background = CALayer()
  private var cards: [Card] = []
  private var hovered: Int?
  /// Each window's shadow and picture layers, for a picture that comes in late.
  private var windowLayers: [WindowID: (shadow: CALayer, image: CALayer)] = [:]

  init(row: OverviewScene.Row, style: OverviewStyle, pictures: WindowCapture.Pictures) {
    self.row = row
    self.style = style
    super.init(frame: CGRect(origin: .zero, size: row.display.frame.size))
    wantsLayer = true
    layer?.backgroundColor = NSColor.black.cgColor
    background.frame = bounds
    background.contents = pictures.backgrounds[row.display.id]
    background.contentsGravity = .resizeAspectFill
    layer?.addSublayer(background)
    root.frame = bounds
    root.isGeometryFlipped = true
    layer?.addSublayer(root)
    let wallpaper = pictures.wallpapers[row.display.id]
    cards = row.cards.map { makeCard($0, wallpaper: wallpaper, pictures: pictures) }
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { nil }

  // MARK: - Drawing

  private func makeCard(
    _ card: OverviewScene.Card, wallpaper: CGImage?, pictures: WindowCapture.Pictures
  ) -> Card {
    let origin = row.display.frame.origin
    var drawn = Card(card: card, frame: card.frame.offsetBy(dx: -origin.x, dy: -origin.y))
    let size = drawn.frame.size
    drawn.holder.frame = drawn.frame
    drawn.holder.shadowColor = NSColor.black.cgColor
    drawn.holder.shadowOpacity = 0.45
    drawn.holder.shadowRadius = 14
    drawn.holder.shadowOffset = CGSize(width: 0, height: 4)
    drawn.holder.shadowPath = CGPath(
      roundedRect: CGRect(origin: .zero, size: size), cornerWidth: Self.cornerRadius,
      cornerHeight: Self.cornerRadius, transform: nil)
    drawn.lift.frame = CGRect(origin: .zero, size: size)
    drawn.clip.frame = drawn.lift.bounds
    drawn.clip.cornerRadius = Self.cornerRadius
    drawn.clip.masksToBounds = true
    drawn.clip.contents = wallpaper
    drawn.clip.contentsGravity = .resizeAspectFill
    drawn.clip.backgroundColor = NSColor.darkGray.cgColor
    drawn.holder.addSublayer(drawn.lift)
    drawn.lift.addSublayer(drawn.clip)
    let scale = size.width / row.display.frame.width
    for window in card.windows {
      let layer = windowLayer(pictures.windows[window.id], at: window, in: card.frame, scale: scale)
      drawn.clip.addSublayer(layer)
      drawn.windows.append((layer, Self.transform(from: window.miniature, to: window.loosened)))
    }
    root.addSublayer(drawn.holder)
    label(drawn)
    return drawn
  }

  /// A window's picture at its miniature, with a soft shadow so windows read as separate.
  private func windowLayer(
    _ picture: CGImage?, at window: OverviewScene.Window, in card: CGRect, scale: CGFloat
  ) -> CALayer {
    let frame = window.miniature.offsetBy(dx: -card.minX, dy: -card.minY)
    let radius = Self.cornerRadius * scale
    let shadow = CALayer()
    shadow.frame = frame
    shadow.shadowColor = NSColor.black.cgColor
    shadow.shadowOpacity = 0.35
    shadow.shadowRadius = 5
    shadow.shadowOffset = .zero
    shadow.shadowPath = CGPath(
      roundedRect: CGRect(origin: .zero, size: frame.size), cornerWidth: radius,
      cornerHeight: radius, transform: nil)
    let image = CALayer()
    image.frame = shadow.bounds
    image.contents = picture
    image.contentsGravity = .resize
    image.minificationFilter = .trilinear
    image.cornerRadius = radius
    image.masksToBounds = true
    shadow.addSublayer(image)
    shadow.opacity = picture == nil ? 0 : 1
    windowLayers[window.id] = (shadow, image)
    return shadow
  }

  /// The workspace's number below its card, in the view's own coordinates (origin at the
  /// bottom left), where text isn't drawn upside down.
  private func label(_ card: Card) {
    card.label.string = NSAttributedString(
      string: "\(card.card.number)",
      attributes: [
        .font: NSFont.systemFont(ofSize: 15, weight: .semibold), .foregroundColor: NSColor.white,
      ])
    card.label.alignmentMode = .center
    card.label.contentsScale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
    card.label.frame = CGRect(
      x: card.frame.minX, y: bounds.height - card.frame.maxY - 30, width: card.frame.width,
      height: 20)
    layer?.addSublayer(card.label)
  }

  private static func transform(from frame: CGRect, to target: CGRect) -> CATransform3D {
    let moved = CATransform3DMakeTranslation(target.midX - frame.midX, target.midY - frame.midY, 0)
    return CATransform3DScale(moved, target.width / frame.width, target.height / frame.height, 1)
  }

  /// What makes `card` cover the whole display.
  private func fullScreen(_ card: Card) -> CATransform3D {
    Self.transform(from: card.frame, to: bounds)
  }

  /// A window's picture that came in after the overview opened: it fades in.
  func show(_ picture: CGImage, of windowID: WindowID) {
    guard let layers = windowLayers[windowID] else { return }
    layers.image.contents = picture
    let fade = CABasicAnimation(keyPath: "opacity")
    fade.fromValue = layers.shadow.presentation()?.opacity ?? 0
    fade.toValue = 1
    fade.duration = Self.lateFade
    layers.shadow.opacity = 1
    layers.shadow.add(fade, forKey: "fade")
  }

  // MARK: - Opening and closing

  func open() {
    for card in cards {
      if card.card.isCurrent {
        card.holder.zPosition = 10
        animate(card.holder, "transform", from: fullScreen(card), to: CATransform3DIdentity)
        animate(card.clip, "cornerRadius", from: 0, to: Self.cornerRadius)
      } else {
        animate(card.holder, "opacity", from: 0, to: 1)
        animate(
          card.holder, "transform", from: CATransform3DMakeScale(0.9, 0.9, 1),
          to: CATransform3DIdentity)
      }
      animate(card.label, "opacity", from: 0, to: 1)
      for window in card.windows {
        animate(window.layer, "transform", from: CATransform3DIdentity, to: window.loose)
      }
    }
    animate(background, "opacity", from: 0, to: 1)
  }

  /// Zooms into the card of `number`, or this display's current one if it has no such card.
  func close(into number: Int?) {
    let target = cards.first { $0.card.number == number } ?? cards.first { $0.card.isCurrent }
    hovered = nil
    for card in cards {
      if card.card.number == target?.card.number {
        card.holder.zPosition = 10
        card.lift.transform = CATransform3DIdentity
        animate(card.holder, "transform", from: CATransform3DIdentity, to: fullScreen(card))
        animate(card.clip, "cornerRadius", from: Self.cornerRadius, to: 0)
        for window in card.windows {
          animate(window.layer, "transform", from: window.loose, to: CATransform3DIdentity)
        }
      } else {
        animate(card.holder, "opacity", from: 1, to: 0)
      }
      animate(card.label, "opacity", from: 1, to: 0)
    }
    animate(background, "opacity", from: 1, to: 0)
  }

  /// Ends at `end`, which stays after the animation.
  private func animate(_ layer: CALayer, _ keyPath: String, from start: Any, to end: Any) {
    layer.removeAnimation(forKey: keyPath)
    let animation = CABasicAnimation(keyPath: keyPath)
    animation.fromValue = start
    animation.toValue = end
    animation.duration = style.duration / .seconds(1)
    animation.timingFunction = Self.ease
    animation.fillMode = .both
    animation.isRemovedOnCompletion = false
    layer.add(animation, forKey: keyPath)
  }

  // MARK: - The pointer

  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    trackingAreas.forEach(removeTrackingArea)
    addTrackingArea(
      NSTrackingArea(
        rect: bounds, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self))
  }

  override func mouseMoved(with event: NSEvent) {
    let number = row.cards.first { $0.frame.contains(location(of: event)) }?.number
    guard number != hovered else { return }
    hovered = number
    CATransaction.begin()
    CATransaction.setAnimationDuration(0.15)
    for card in cards {
      card.lift.transform =
        card.card.number == number ? CATransform3DMakeScale(1.035, 1.035, 1) : CATransform3DIdentity
    }
    CATransaction.commit()
  }

  override func mouseDown(with event: NSEvent) {
    onClick(location(of: event))
  }

  /// Where `event` happened, in Accessibility coordinates.
  private func location(of event: NSEvent) -> CGPoint {
    let point = convert(event.locationInWindow, from: nil)
    return CGPoint(
      x: row.display.frame.minX + point.x, y: row.display.frame.minY + bounds.height - point.y)
  }
}
