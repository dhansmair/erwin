import QuartzCore

/// The card under the pointer grows a little, in the overview fully shown. A lifted card is
/// larger than its place, which during the zoom is larger than the display, so it drops at once
/// when the zoom starts.
@MainActor
final class OverviewCardLift {
  private static let scale: CGFloat = 1.035
  private static let duration = 0.15

  /// Each card's layer that grows, by workspace number.
  private let layers: [Int: CALayer]
  private var lifted: Int?

  init(layers: [Int: CALayer]) {
    self.layers = layers
  }

  /// Grows the card of `number`, and shrinks the one lifted before; nil lifts none.
  func lift(_ number: Int?) {
    guard number != lifted else { return }
    lifted = number
    CATransaction.begin()
    CATransaction.setAnimationDuration(Self.duration)
    setTransforms()
    CATransaction.commit()
  }

  /// Shrinks the lifted card back to its place at once.
  func drop() {
    guard lifted != nil else { return }
    lifted = nil
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    setTransforms()
    CATransaction.commit()
  }

  private func setTransforms() {
    for (number, layer) in layers {
      layer.transform =
        number == lifted
        ? CATransform3DMakeScale(Self.scale, Self.scale, 1) : CATransform3DIdentity
    }
  }
}
