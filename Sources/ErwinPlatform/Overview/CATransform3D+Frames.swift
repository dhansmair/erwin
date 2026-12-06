import QuartzCore

extension CATransform3D {
  /// Moves and scales `frame` onto `target`, about their middles.
  init(moving frame: CGRect, to target: CGRect) {
    let moved = CATransform3DMakeTranslation(target.midX - frame.midX, target.midY - frame.midY, 0)
    self = CATransform3DScale(moved, target.width / frame.width, target.height / frame.height, 1)
  }
}
