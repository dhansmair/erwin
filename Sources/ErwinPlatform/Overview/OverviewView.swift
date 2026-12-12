import AppKit
import ErwinCore
import ErwinRuntime

/// One display's row of the overview, drawn in layers: the wallpaper behind, sharp at first and
/// blurred as it opens, then each workspace's windows' pictures with the workspace numbers below.
/// A workspace has no background of its own: its card is where its windows are. Everything is drawn
/// from a progress between the display as it is (0) and the overview (1), as `OverviewZoom` has
/// it: it opens by zooming out of the current workspace and closes by zooming into a card, so its
/// first and last frames are the display as it is. With outlines they can't be, so the whole row
/// fades in with the progress as well. A display link moves the progress over time.
final class OverviewView: NSView {
  /// One workspace's layers: `holder` carries the zoom, `lift` grows while the card is selected
  /// and holds the windows.
  private struct Card {
    let card: OverviewScene.Card
    /// The card in `root`'s coordinates.
    let frame: CGRect
    let holder = CALayer()
    let lift = CALayer()
    let label = CATextLayer()
    var windows: [OverviewWindowLayer] = []
  }

  /// The progress moving over time, from the display link's first frame.
  private struct Run {
    let motion: OverviewMotion
    var startTime: CFTimeInterval?
    let completion: () -> Void
  }

  private static let log = ErwinLog(category: "indicator")

  /// What a click hits, in Accessibility coordinates.
  var onClick: (CGPoint) -> Void = { _ in }
  private(set) var row: OverviewScene.Row
  private let style: OverviewStyle
  /// Its first frame isn't the display as it is: everything fades in as it opens.
  private let fadesIn: Bool
  /// The share of the opening the fade takes, so the outlines and the real windows show through
  /// each other only briefly: they don't look alike, so the two read as a mismatch.
  private static let fadeShare = 0.1
  /// Holds the cards with its origin at the top left, as Accessibility's coordinates have it.
  private let root = CALayer()
  /// The wallpaper as it is on the display, and over it its blurred copy, which fades in as the
  /// overview opens.
  private let sharpWallpaper = CALayer()
  private let blurredWallpaper = CALayer()
  /// Around the current workspace's card, or between two cards while a swipe moves it.
  private let highlight = OverviewHighlightLayer()
  /// Where `highlight` is along the row, in cards, while a swipe moves it; else on the current
  /// workspace.
  private var highlightPosition: Double?
  private var cards: [Card] = []
  private var cardLift = OverviewCardLift(layers: [:])
  private var zoom: OverviewZoom
  /// Where the drawing is now: 0 until it opens.
  private var progress = 0.0
  /// Drawn where the fingers are, each time they move, rather than catching up with them.
  private var isFollowing = false
  /// Shown part of the way into a swipe up: where the fingers were then is its first frame.
  private var lateStart: LateStart?
  private var run: Run?
  private var link: CADisplayLink?
  /// For a picture that comes in late.
  private var windowLayers: [WindowID: OverviewWindowLayer] = [:]

  init(row: OverviewScene.Row, style: OverviewStyle, opening: OverviewOpening) {
    self.row = row
    self.style = style
    fadesIn = opening.fadesIn
    zoom = OverviewZoom(row: row, target: nil)
    super.init(frame: CGRect(origin: .zero, size: row.display.frame.size))
    wantsLayer = true
    layer?.backgroundColor = NSColor.black.cgColor
    for (layer, picture) in [
      (sharpWallpaper, opening.wallpapers[row.display.id]?.sharpPicture),
      (blurredWallpaper, opening.wallpapers[row.display.id]?.blurredPicture),
    ] {
      layer.frame = bounds
      layer.contents = picture
      layer.contentsGravity = .resizeAspectFill
      self.layer?.addSublayer(layer)
    }
    root.frame = bounds
    root.isGeometryFlipped = true
    layer?.addSublayer(root)
    cards = row.cards.map { makeCard($0, opening: opening) }
    cardLift = OverviewCardLift(
      layers: Dictionary(uniqueKeysWithValues: cards.map { ($0.card.number, $0.lift) }))
    root.addSublayer(highlight.layer)
    apply(progress: 0)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { nil }

  // MARK: - Drawing

  private func makeCard(_ card: OverviewScene.Card, opening: OverviewOpening) -> Card {
    let origin = row.display.frame.origin
    var drawn = Card(card: card, frame: card.frame.offsetBy(dx: -origin.x, dy: -origin.y))
    let size = drawn.frame.size
    drawn.holder.frame = drawn.frame
    drawn.lift.frame = CGRect(origin: .zero, size: size)
    drawn.holder.addSublayer(drawn.lift)
    for window in card.windows {
      let drawnWindow = OverviewWindowLayer(
        window, in: card.frame, content: opening.content(of: window.id))
      drawn.lift.addSublayer(drawnWindow.layer)
      drawn.windows.append(drawnWindow)
      windowLayers[window.id] = drawnWindow
    }
    root.addSublayer(drawn.holder)
    label(drawn)
    return drawn
  }

  /// The workspace's number below its card, in the view's own coordinates (origin at the
  /// bottom left), where text isn't drawn upside down; `apply` places it.
  private func label(_ card: Card) {
    card.label.string = NSAttributedString(
      string: "\(card.card.number)",
      attributes: [
        .font: NSFont.systemFont(ofSize: 15, weight: .semibold), .foregroundColor: NSColor.white,
      ])
    card.label.alignmentMode = style.axis == .vertical ? .right : .center
    card.label.contentsScale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
    layer?.addSublayer(card.label)
  }

  /// What a window shows changed after the overview opened: a picture that came in late.
  func show(_ content: OverviewWindowContent, of windowID: WindowID) {
    windowLayers[windowID]?.show(content)
  }

  /// The display's current workspace changed while shown, or a swipe ended: `row` has the same
  /// cards, where they are drawn. The highlight glides or hops to the current one.
  func update(_ row: OverviewScene.Row) {
    guard row.cards.map(\.number) == self.row.cards.map(\.number) else {
      Self.log.warning(
        "overview update skipped - display \(row.display.id) - its workspaces changed while shown")
      return
    }
    // A config change while shown (`overview.wrap-at`) lays the cards out anew; the drawn ones stay.
    guard row.cards.map(\.frame) == self.row.cards.map(\.frame) else {
      Self.log.warning(
        "overview update skipped - display \(row.display.id) - its cards moved while shown")
      return
    }
    let from = highlightPosition ?? Double(self.row.currentIndex)
    self.row = row
    highlightPosition = nil
    cardLift.select(nil, isShown: isShown)
    aim(at: nil)
    apply(progress: progress, moving: row.highlightMove(from: from))
  }

  /// The card of `number` is selected: the highlight glides or hops there and the card lifts. A
  /// card on another display puts the highlight back on the current workspace. During the zoom
  /// each step draws the highlight anew, so it goes there at once.
  func select(_ number: Int) {
    let index = row.cards.firstIndex { $0.number == number }
    let from = highlightPosition ?? Double(row.currentIndex)
    highlightPosition = index.map(Double.init)
    cardLift.select(index.map { row.cards[$0].number }, isShown: isShown)
    apply(progress: progress, moving: isShown ? row.highlightMove(from: from, to: index) : nil)
  }

  /// Settled shown: a card may lift.
  private var isShown: Bool { run == nil && !isFollowing && progress >= 1 }

  /// Follows a sideways swipe: the highlight at `position` along the row, in cards.
  func highlight(at position: Double) {
    highlightPosition = position
    apply(progress: progress)
  }

  // MARK: - Opening and closing

  /// Draws it where the fingers are, at `progress`, zoomed out of this display's current
  /// workspace. Shown for the first time part of the way into a swipe up, that is its first frame
  /// (`LateStart`); after a settle cut short, it catches up over a short motion rather
  /// than jumping.
  func follow(_ progress: Double) {
    aim(at: nil)
    cardLift.drop()
    if run == nil, !isFollowing, self.progress == 0 {
      lateStart = LateStart(at: progress)
      isFollowing = true
    }
    let drawn = lateStart?.drawn(at: progress) ?? progress
    guard run != nil || !isFollowing else {
      apply(progress: drawn)
      return
    }
    let catchingUp = OverviewMotion(
      from: self.progress, to: drawn, wholeDuration: style.duration, curve: .easeOut)
    start(catchingUp) {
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
    lateStart = nil
    if motion.end <= 0 {
      highlightPosition = zoom.target.flatMap(row.position(ofCard:))
    }
    if motion.end < 1 { cardLift.drop() }
    start(motion.starting(at: progress), completion: completion)
  }

  private func aim(at number: Int?) {
    let aimed = OverviewZoom(row: row, target: number)
    guard aimed.target != zoom.target else { return }
    zoom = aimed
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
    let motion = run.motion
    apply(
      progress: zoom.progress(
        from: motion.start, to: motion.end, share: motion.share(after: elapsed)))
    guard run.motion.isFinished(after: elapsed) else {
      self.run = run
      return
    }
    self.run = nil
    stopLink()
    if isShown { cardLift.liftSelected() }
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

  /// Draws the row at `progress`: the wallpaper blurring, each card where the camera puts it, its
  /// windows between where they are on the display and where they rest, the current one's
  /// border, and its number.
  private func apply(progress: Double, moving move: OverviewHighlightMove? = nil) {
    Self.log.debug(
      "overview drawn - display \(row.display.id) - progress \(String(format: "%.4f", progress))")
    self.progress = progress
    let camera = zoom.camera(at: progress)
    let origin = row.display.frame.origin
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    blurredWallpaper.opacity = Float(progress.clamped(to: 0...1))
    if fadesIn { alphaValue = (progress / Self.fadeShare).clamped(to: 0...1) }
    for card in cards {
      let drawn = camera.apply(card.card.frame).offsetBy(dx: -origin.x, dy: -origin.y)
      card.holder.transform = CATransform3D(moving: card.frame, to: drawn)
      for drawnWindow in card.windows {
        let window = drawnWindow.window
        drawnWindow.layer.transform = CATransform3D(
          moving: window.miniature, to: zoom.frame(of: window, at: progress))
      }
      let label = style.labelFrame(of: drawn)
      card.label.frame = CGRect(
        x: label.minX, y: bounds.height - label.maxY, width: label.width, height: label.height)
      card.label.opacity = Float(progress.clamped(to: 0...1))
    }
    placeHighlight(camera: camera, moving: move)
    CATransaction.commit()
  }

  /// The highlight around the card at its position, or between the two it is between, as the
  /// camera draws them; with a `move`, getting there over time.
  private func placeHighlight(camera: OverviewZoom.Camera, moving move: OverviewHighlightMove?) {
    guard let target = row.highlight(at: highlightPosition) else { return }
    let origin = row.display.frame.origin
    func drawn(_ around: OverviewHighlight) -> OverviewHighlight {
      OverviewHighlight(
        frame: camera.apply(around.frame).offsetBy(dx: -origin.x, dy: -origin.y),
        opacity: around.opacity)
    }
    let drawnMove: OverviewHighlightMove? =
      switch move {
      case .hop(let leaving, let arriving): .hop(leaving: drawn(leaving), arriving: drawn(arriving))
      case .glide, nil: move
      }
    highlight.place(drawn(target), moving: drawnMove, shown: progress)
  }

  // MARK: - The pointer

  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

  override func mouseDown(with event: NSEvent) {
    onClick(location(of: event))
  }

  /// The point of the row under `event`, in Accessibility coordinates, as the zoom draws it now.
  private func location(of event: NSEvent) -> CGPoint {
    let point = convert(event.locationInWindow, from: nil)
    let drawn = CGPoint(
      x: row.display.frame.minX + point.x, y: row.display.frame.minY + bounds.height - point.y)
    return zoom.camera(at: progress).point(drawnAt: drawn)
  }
}
