import ErwinCore
import QuartzCore

/// One group of a picture slide (the leaving windows or the entering ones): a layer the size of
/// the panel, holding the pictures, that moves as one and scales about its own middle, which
/// moves with it.
@MainActor
final class PictureGroup {
  private let layer = CALayer()
  private let motion: PictureSlide.GroupMotion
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

  /// `frame` in the panel's layer coordinates: the window's at no offset, a leaving one where it
  /// was, an entering one in its slot. `rank` is its place in the stacking order, 0 in front, so
  /// pictures can be added in any order.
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

  /// The group's position at `offset`, given in Accessibility's points, whose y grows downwards.
  private func position(_ offset: CGVector) -> CGPoint {
    CGPoint(x: middle.x + offset.dx, y: middle.y - offset.dy)
  }

  private func animation(_ key: String, from start: Any, to end: Any, _ seconds: Double)
    -> CABasicAnimation
  {
    let animation = CABasicAnimation(keyPath: key)
    animation.fromValue = start
    animation.toValue = end
    animation.duration = seconds
    animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
    return animation
  }
}
