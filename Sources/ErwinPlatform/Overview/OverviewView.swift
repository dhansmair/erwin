import AppKit
import ErwinCore

/// One display's row of the overview, drawn in layers: the wallpaper behind, a card per
/// workspace with its windows' pictures, and the workspace numbers below. Everything is drawn
/// from a progress between the display as it is (0) and the overview (1), as `OverviewZoom` has
/// it: it opens by zooming out of the current workspace and closes by zooming into a card, so its
/// first and last frames are the display as it is. A display link moves the progress over time.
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
    /// Each window's layer, framed at its miniature, and the window it shows.
    var windows: [(layer: CALayer, window: OverviewScene.Window)] = []
  }

  /// The progress moving over time, from the display link's first frame.
  private struct Run {
    let motion: OverviewMotion
    var startTime: CFTimeInterval?
    let completion: () -> Void
  }

  private static let cornerRadius: CGFloat = 10
  /// How long a picture that comes in late takes to fade in, in seconds.
  private static let lateFade = 0.15

  /// What a click hits, in Accessibility coordinates.
  var onClick: (CGPoint) -> Void = { _ in }
  let row: OverviewScene.Row
  private let style: OverviewStyle
  /// Holds the cards with its origin at the top left, as Accessibility's coordinates have it.
  private let root = CALayer()
  private let background = CALayer()
  private var cards: [Card] = []
  private var hovered: Int?
  private var zoom: OverviewZoom
  /// Where the drawing is now: 0 until it opens.
  private(set) var progress = 0.0
  /// Drawn where the fingers are, each time they move, rather than catching up with them.
  private var isFollowing = false
  private var run: Run?
  private var link: CADisplayLink?
  /// Each window's shadow and picture layers, for a picture that comes in late.
  private var windowLayers: [WindowID: (shadow: CALayer, image: CALayer)] = [:]

  init(row: OverviewScene.Row, style: OverviewStyle, pictures: WindowCapture.Pictures) {
    self.row = row
    self.style = style
    zoom = OverviewZoom(row: row, target: nil)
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
    apply(progress: 0)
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
      drawn.windows.append((layer, window))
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
  /// bottom left), where text isn't drawn upside down; `apply` places it.
  private func label(_ card: Card) {
    card.label.string = NSAttributedString(
      string: "\(card.card.number)",
      attributes: [
        .font: NSFont.systemFont(ofSize: 15, weight: .semibold), .foregroundColor: NSColor.white,
      ])
    card.label.alignmentMode = .center
    card.label.contentsScale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
    layer?.addSublayer(card.label)
  }

  private static func transform(from frame: CGRect, to target: CGRect) -> CATransform3D {
    let moved = CATransform3DMakeTranslation(target.midX - frame.midX, target.midY - frame.midY, 0)
    return CATransform3DScale(moved, target.width / frame.width, target.height / frame.height, 1)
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

  /// Draws it at `progress`, following the fingers, zoomed out of the card of `number` or this
  /// display's current one. While the drawing lags behind (its first frames, or a settle cut
  /// short), it catches up over a short motion rather than jumping.
  func follow(_ progress: Double, into number: Int?) {
    aim(at: number)
    guard run != nil || !isFollowing else {
      apply(progress: progress)
      return
    }
    start(OverviewMotion(from: self.progress, to: progress, wholeDuration: style.duration)) {
      [weak self] in self?.isFollowing = true
    }
  }

  /// Moves it as `motion` has it, shown or closed into the card of `number` (this display's
  /// current one if it has no such card); `completion` runs once it is there.
  func settle(
    _ motion: OverviewMotion, into number: Int?, completion: @escaping () -> Void = {}
  ) {
    aim(at: number)
    isFollowing = false
    if motion.end <= 0 {
      hovered = nil
      for card in cards { card.lift.transform = CATransform3DIdentity }
    }
    start(motion, completion: completion)
  }

  private func aim(at number: Int?) {
    guard OverviewZoom(row: row, target: number).target != zoom.target else { return }
    zoom = OverviewZoom(row: row, target: number)
  }

  private func start(_ motion: OverviewMotion, completion: @escaping () -> Void) {
    run = Run(motion: motion, completion: completion)
    if link == nil {
      let link = displayLink(target: self, selector: #selector(step))
      link.add(to: .main, forMode: .common)
      self.link = link
    }
  }

  @objc private func step(_ link: CADisplayLink) {
    guard var run else {
      stopLink()
      return
    }
    let start = run.startTime ?? link.timestamp
    run.startTime = start
    let elapsed = Duration.seconds(link.targetTimestamp - start)
    apply(progress: run.motion.progress(after: elapsed))
    guard run.motion.isFinished(after: elapsed) else {
      self.run = run
      return
    }
    self.run = nil
    stopLink()
    run.completion()
  }

  private func stopLink() {
    link?.invalidate()
    link = nil
  }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    if window == nil { stopLink() }
  }

  /// Draws the row at `progress`: each card where the camera puts it, its corners, its windows
  /// between where they are on the display and a little apart, and its number.
  private func apply(progress: Double) {
    self.progress = progress
    let camera = zoom.camera(at: progress)
    let origin = row.display.frame.origin
    let radius = zoom.cornerRadius(Self.cornerRadius, at: progress)
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    for card in cards {
      let drawn = camera.apply(card.card.frame).offsetBy(dx: -origin.x, dy: -origin.y)
      card.holder.transform = Self.transform(from: card.frame, to: drawn)
      card.clip.cornerRadius = radius
      for (layer, window) in card.windows {
        layer.transform = Self.transform(
          from: window.miniature, to: zoom.frame(of: window, at: progress))
      }
      card.label.frame = CGRect(
        x: drawn.minX, y: bounds.height - drawn.maxY - 30, width: drawn.width, height: 20)
      card.label.opacity = Float(progress.clamped(to: 0...1))
    }
    CATransaction.commit()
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
