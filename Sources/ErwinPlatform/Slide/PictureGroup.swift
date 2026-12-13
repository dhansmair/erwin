import ErwinCore
import QuartzCore

/// One group of a picture slide (the leaving windows or the entering ones): a layer the size of
/// the panel, holding the pictures, that moves as one and scales about its own middle, which
/// moves with it.
@MainActor
final class PictureGroup {
  private let layer = CALayer()
  private var motion: PictureSlide.GroupMotion
  private let middle: CGPoint

  /// Added to `root` where `motion` starts.
  init(on root: CALayer, motion: PictureSlide.GroupMotion) {
    self.motion = motion
    middle = CGPoint(x: root.bounds.midX, y: root.bounds.midY)
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    layer.frame = root.bounds
    layer.position = position(motion.startOffset)
    layer.setValue(motion.startScale, forKeyPath: "transform.scale")
    root.addSublayer(layer)
    CATransaction.commit()
  }

  /// `frame` in the panel's layer coordinates: the picture's, shadow included, at no offset, with
  /// a leaving window where it was, an entering one in its slot. `rank` is its place in the
  /// stacking order, 0 in front, so pictures can be added in any order.
  func add(_ picture: CGImage, at frame: CGRect, rank: Int) {
    let piece = CALayer()
    piece.zPosition = -CGFloat(rank)
    piece.contents = picture
    piece.contentsGravity = .resize
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    piece.frame = frame
    layer.addSublayer(piece)
    CATransaction.commit()
  }

  /// Moves the group from where its motion starts to where it ends over `seconds`, eased in and
  /// out, and leaves it there.
  func start(over seconds: Double) {
    let end = position(motion.endOffset)
    layer.add(
      animation("position", from: NSValue(point: layer.position), to: NSValue(point: end), seconds),
      forKey: "slide")
    layer.add(
      animation("transform.scale", from: motion.startScale, to: motion.endScale, seconds),
      forKey: "scale")
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    layer.position = end
    layer.setValue(motion.endScale, forKeyPath: "transform.scale")
    CATransaction.commit()
  }

  func remove() {
    layer.removeFromSuperlayer()
  }

  /// At once, with no fade.
  var isHidden: Bool {
    get { layer.isHidden }
    set {
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      layer.isHidden = newValue
      CATransaction.commit()
    }
  }

  /// Moves along `motion` from now on, where it stands: a swipe that changes side changes the
  /// leaving group's way.
  func follow(_ motion: PictureSlide.GroupMotion) {
    self.motion = motion
  }

  /// Puts the group `progress` of the way along its motion at once, as the fingers have it.
  func show(at progress: Double) {
    layer.removeAllAnimations()
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    layer.position = position(motion.offset(at: progress))
    layer.setValue(motion.scale(at: progress), forKeyPath: "transform.scale")
    CATransaction.commit()
  }

  /// Moves the group from where it is shown to `progress` of the way along its motion over
  /// `seconds`, slowing down at the end: it starts moving, as the fingers were.
  func settle(to progress: Double, over seconds: Double) {
    let end = position(motion.offset(at: progress))
    let endScale = motion.scale(at: progress)
    let current = layer.presentation() ?? layer
    let startScale = current.value(forKeyPath: "transform.scale") ?? motion.startScale
    let ease = CAMediaTimingFunction(name: .easeOut)
    layer.add(
      animation(
        "position", from: NSValue(point: current.position), to: NSValue(point: end),
        seconds, ease),
      forKey: "slide")
    layer.add(
      animation("transform.scale", from: startScale, to: endScale, seconds, ease),
      forKey: "scale")
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    layer.position = end
    layer.setValue(endScale, forKeyPath: "transform.scale")
    CATransaction.commit()
  }

  /// The group's position at `offset`, given in Accessibility's points, whose y grows downwards.
  private func position(_ offset: CGVector) -> CGPoint {
    CGPoint(x: middle.x + offset.dx, y: middle.y - offset.dy)
  }

  private func animation(
    _ key: String, from start: Any, to end: Any, _ seconds: Double,
    _ timing: CAMediaTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
  ) -> CABasicAnimation {
    let animation = CABasicAnimation(keyPath: key)
    animation.fromValue = start
    animation.toValue = end
    animation.duration = seconds
    animation.timingFunction = timing
    return animation
  }
}
