import QuartzCore

/// The selected card grows a little, in the overview fully shown. A lifted card is larger than
/// its place, which during the zoom is larger than the display, so it drops at once when the zoom
/// starts, and lifts again once the overview is shown.
@MainActor
final class OverviewCardLift {
  private static let scale: CGFloat = 1.035
  private static let duration = 0.15

  /// Each card's layer that grows, by workspace number.
  private let layers: [Int: CALayer]
  private var lifted: Int?
  private var selected: Int?

  init(layers: [Int: CALayer]) {
    self.layers = layers
  }

  /// The card of `number` is selected, nil none: it lifts now if the overview `isShown`, else
  /// once it is (`liftSelected`).
  func select(_ number: Int?, isShown: Bool) {
    selected = number
    if isShown { liftSelected() }
  }

  /// Grows the selected card, and shrinks the one lifted before.
  func liftSelected() {
    lift(selected)
  }

  private func lift(_ number: Int?) {
    guard number != lifted else { return }
    lifted = number
    CATransaction.begin()
    CATransaction.setAnimationDuration(Self.duration)
    setTransforms()
    CATransaction.commit()
  }

  /// Shrinks the lifted card back to its place at once; the selection stays.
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
