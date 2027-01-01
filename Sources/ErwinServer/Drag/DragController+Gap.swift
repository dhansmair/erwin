import CoreGraphics
import ErwinCore

/// Dragging the gap between two tiled windows.
extension DragController {
  /// The gap between two tiled windows at `location`, on the workspace in view there.
  func gap(at location: CGPoint, model: Model) -> GapGrab? {
    let tiling = context.tiling(of: model.rows)
    guard context.isTiling(model), context.allowsDrag,
      let position = tiling.position(under: location),
      let gap = GapGrab(at: location, among: tiling.restingPlacements(at: position)),
      isDivider(gap, at: position, in: model)
    else { return nil }
    return gap
  }

  /// Whether the layout moves anything when the gap is dragged one way or the other: the space
  /// between a window and one parked beside it can be the edge of the layout.
  private func isDivider(_ gap: GapGrab, at position: Int, in model: Model) -> Bool {
    guard let slot = context.tiling(of: model.rows).slot(of: gap.windowID)?.frame,
      let area = context.display(for: model.rows.entries[position].key)?.visibleFrame
    else { return false }
    return [-20, 20].contains { distance in
      var workspace = model.rows[position].current
      let frame = slot.resizing(gap.edge, by: CGVector(dx: distance, dy: distance))
      return workspace.resize(gap.windowID, to: frame, in: area, gaps: context.gaps)
    }
  }

  /// A drag in a gap resizes the window before it through the layout, as a resize with the
  /// modifier does, but leaves the focus where it is: a divider isn't a window.
  func beginGapGrab(_ gap: GapGrab, at start: CGPoint, model: Model) -> DragSession? {
    guard let slot = context.tiling(of: model.rows).slot(of: gap.windowID) else { return nil }
    var session = DragSession(windowID: gap.windowID)
    session.isResize = true
    session.grab = ModifierGrab(
      kind: .gap, start: start, frame: slot.frame, edges: gap.edge, isFloated: false)
    context.log.info(
      "window resizing started - \(context.name(of: gap.windowID)) - by the gap beside it")
    return session
  }
}
