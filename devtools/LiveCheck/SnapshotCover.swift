// The panel `snapshot-slide` puts over a display: pictures on it, and the slide of them.

import AppKit
import ApplicationServices

/// The panel over the display, and the one slide of pictures it shows.
@MainActor
final class Cover {
  private let display: Display
  private let wallpaper: CGImage?
  private let options: SnapshotOptions
  private let panel: NSPanel

  init(display: Display, wallpaper: CGImage?, options: SnapshotOptions) {
    self.display = display
    self.wallpaper = wallpaper
    self.options = options
    let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
    let visible = display.visible
    panel = NSPanel(
      contentRect: CGRect(
        x: visible.minX, y: primaryHeight - visible.maxY, width: visible.width,
        height: visible.height),
      styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    panel.isOpaque = true
    panel.backgroundColor = .black
    panel.hasShadow = false
    panel.level = .statusBar
    panel.animationBehavior = .none
    panel.ignoresMouseEvents = true
    panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
    panel.contentView = NSView(frame: CGRect(origin: .zero, size: visible.size))
    panel.contentView?.wantsLayer = true
    panel.contentView?.layer?.masksToBounds = true
  }

  /// Takes the pictures of the windows that are on screen, puts the panel up, moves every real
  /// window to where it ends up under the panel, takes the pictures of the windows that arrive
  /// (a window off screen draws nothing, so it can only be taken once it is on screen), slides
  /// them all by `delta` over `seconds`, then lifts the panel.
  func slide(
    _ moves: (staying: [Move], arriving: [Move]), by delta: CGFloat, over seconds: Double
  ) {
    let started = ContinuousClock.now
    let leaving = show(pieces(moves.staying))
    // Whatever else happens, the panel doesn't stay.
    let safety = Timer.scheduledTimer(withTimeInterval: seconds + 3, repeats: false) { _ in
      MainActor.assumeIsolated {
        print("  safety timer: lifting")
        self.panel.orderOut(nil)
      }
    }
    print("  panel up after \(ContinuousClock.now - started)")
    for move in moves.staying + moves.arriving {
      Accessibility.setOrigin(move.final, of: move.mover.element)
    }
    let arriving = group(pieces(moves.arriving))
    print("  windows moved, arriving ones taken, after \(ContinuousClock.now - started)")

    var finished = false
    animate(leaving: leaving, arriving: arriving, by: delta, over: seconds) { finished = true }
    let begun = ContinuousClock.now
    let deadline = Date(timeIntervalSinceNow: seconds + 1)
    while !finished && Date() < deadline {
      RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.005))
    }
    print("  animation \(finished ? "finished" : "TIMED OUT") after \(ContinuousClock.now - begun)")
    if options.neverLift {
      while safety.isValid { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05)) }
    } else {
      lift()
    }
    safety.invalidate()
    print("  total \(ContinuousClock.now - started)")
  }

  /// Lays the wallpaper and the pieces on the panel and orders it front; the group of the pieces.
  private func show(_ pieces: [Piece]) -> CALayer {
    panel.contentView?.layer?.sublayers = nil
    if let wallpaper, let root = panel.contentView?.layer {
      let layer = CALayer()
      layer.contents = wallpaper
      layer.frame = local(display.frame)
      root.addSublayer(layer)
    }
    let leaving = group(pieces)
    panel.alphaValue = options.alpha
    panel.orderFrontRegardless()
    CATransaction.flush()
    return leaving
  }

  /// One workspace's pictures in a layer the size of the panel, so they move and scale as one,
  /// around the middle of the display.
  private func group(_ pieces: [Piece]) -> CALayer {
    let group = CALayer()
    if let root = panel.contentView?.layer {
      group.frame = root.bounds
      root.addSublayer(group)
    }
    for piece in pieces {
      let layer = CALayer()
      layer.contents = piece.picture
      layer.frame = local(CGRect(origin: piece.from, size: piece.size))
      layer.contentsGravity = .resize
      group.addSublayer(layer)
    }
    return group
  }

  /// Slides both groups by `delta`, the leaving one shrinking to the scale as it goes and the
  /// arriving one growing from it.
  private func animate(
    leaving: CALayer, arriving: CALayer, by delta: CGFloat, over seconds: Double,
    completion: @escaping () -> Void
  ) {
    CATransaction.begin()
    CATransaction.setCompletionBlock(completion)
    let shrunk = options.scale
    for (layer, scales) in [(leaving, (1.0, shrunk)), (arriving, (shrunk, 1.0))] {
      let key = options.isVertical ? "position.y" : "position.x"
      let start = options.isVertical ? layer.position.y : layer.position.x
      layer.add(
        animation(key, begin: start, end: start + delta, over: seconds), forKey: "slide")
      layer.add(
        animation("transform.scale", begin: scales.0, end: scales.1, over: seconds),
        forKey: "scale")
    }
    CATransaction.commit()
    CATransaction.flush()
  }

  private func animation(
    _ key: String, begin: Double, end: Double, over seconds: Double
  ) -> CABasicAnimation {
    let animation = CABasicAnimation(keyPath: key)
    animation.fromValue = begin
    animation.toValue = end
    animation.duration = seconds
    animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
    animation.fillMode = .forwards
    animation.isRemovedOnCompletion = false
    return animation
  }

  /// Fades the panel out and orders it out.
  private func lift() {
    NSAnimationContext.runAnimationGroup { context in
      context.duration = options.fade
      panel.animator().alphaValue = 0
    }
    RunLoop.main.run(until: Date(timeIntervalSinceNow: options.fade + 0.02))
    panel.orderOut(nil)
  }

  /// A rectangle in Accessibility points as the panel's layer coordinates (y up from its bottom).
  private func local(_ rect: CGRect) -> CGRect {
    CGRect(
      x: rect.minX - display.visible.minX,
      y: display.visible.height - (rect.maxY - display.visible.minY), width: rect.width,
      height: rect.height)
  }
}
