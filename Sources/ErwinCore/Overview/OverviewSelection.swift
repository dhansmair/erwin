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

  /// Something else moved the border (a switch): the selection goes, and the pointer must move
  /// clearly from where it is again before it selects.
  package mutating func rearm() {
    anchor = pointer
    hasMoved = false
    selected = nil
  }

  /// The overview shows `scene` now, its current workspaces changed.
  package mutating func show(_ scene: OverviewScene) {
    self.scene = scene
    if let selected, !scene.rows.contains(where: { $0.cards.contains { $0.number == selected } }) {
      self.selected = nil
    }
  }

  /// The selected card, unless it is already its display's current workspace: closing then
  /// switches nothing.
  package var switchTarget: Int? {
    guard let selected else { return nil }
    let card = scene.rows.lazy.flatMap(\.cards).first { $0.number == selected }
    return card?.isCurrent == false ? selected : nil
  }
}
