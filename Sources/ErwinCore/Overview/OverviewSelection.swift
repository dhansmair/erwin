import CoreGraphics

/// The card the overview closes into, chosen by pointing at it. Only a clear move of the pointer
/// counts: where it rests when the overview opens is often another workspace's card, since the
/// middle of a display is, and closing into that surprised. Until the pointer has gone
/// `threshold` from where it was then (`anchor`), nothing is selected; after that, the card under
/// it is, as a click on it would pick it. Off the cards the selection stays.
package struct OverviewSelection: Equatable, Sendable {
  /// How far the pointer must go from where it was, in points, for its moves to select.
  package static let threshold = 24.0

  package private(set) var scene: OverviewScene
  /// The workspace whose card is selected; nil until the pointer has moved clearly.
  package private(set) var selected: Int?
  private var anchor: CGPoint
  private var pointer: CGPoint
  private var hasMoved = false

  package init(scene: OverviewScene, anchor: CGPoint) {
    self.scene = scene
    self.anchor = anchor
    pointer = anchor
  }

  /// The pointer is at `point`. Returns whether the selection changed.
  package mutating func move(to point: CGPoint) -> Bool {
    pointer = point
    if !hasMoved {
      guard hypot(point.x - anchor.x, point.y - anchor.y) >= Self.threshold else { return false }
      hasMoved = true
    }
    guard let card = scene.card(at: point), card.number != selected else { return false }
    selected = card.number
    return true
  }

  /// The pointer is at `point` while something else moves the border (a sideways swipe): it
  /// selects nothing, but a re-arm counts from there.
  package mutating func notePointer(at point: CGPoint) {
    pointer = point
  }

  /// Something else moved the border (a switch), and the overview shows `scene` now: the
  /// selection goes, and the pointer must move clearly from where it is again before it selects.
  package mutating func rearm(showing scene: OverviewScene) {
    self.scene = scene
    anchor = pointer
    hasMoved = false
    selected = nil
  }
}
