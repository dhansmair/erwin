import ErwinCore

/// A window carried onto the workspace on screen on another display.
extension WorkspaceController {
  /// What a carry of `windowID` to workspace `number` starts from, if it is carried at all: it is
  /// on screen, and so is that workspace, on another display, and `animations.retile` isn't zero.
  /// `nil` otherwise, before anything is read for it.
  func carryStart(of windowID: WindowID, to number: Int, in rows: DisplayRows) -> CarryStart? {
    guard context.config.animations.retile > 0,
      rows.focused.index(showing: windowID) == rows.focused.currentIndex,
      let target = rows.location(ofNumber: number),
      target.index == rows[target.position].currentIndex,
      let window = context.currentPlacements(of: [windowID]).first
    else { return nil }
    let source = rows.focusedKey
    let targetKey = rows.keys[target.position]
    return CarryStart(
      source: source, target: targetKey,
      slots: tiling(rows).restingPlacements(on: [source, targetKey]), window: window)
  }

  /// The window travels into its slot there, landing last, while that display makes room and
  /// the one it left closes the gap, over `animations.retile`. `nil` where it jumps instead: a
  /// scrolling layout on either display, or a window with no slot there (a floated one).
  func carryAcross(_ windowID: WindowID, from start: CarryStart, rows: DisplayRows) -> Transition? {
    let duration = Duration.milliseconds(context.config.animations.retile)
    guard let source = context.display(for: start.source),
      let target = context.display(for: start.target),
      !rows.entries.contains(where: { start.displays.contains($0.key) && $0.row.current.scrolls })
    else { return nil }
    let slots = tiling(rows).restingPlacements(on: start.displays)
    guard let slot = slots.first(where: { $0.id == windowID }) else { return nil }
    return Transition(
      carrying: start.window, from: source, into: slot.frame, on: target, retiling: start.slots,
      to: slots, duration: duration)
  }

  private func tiling(_ rows: DisplayRows) -> TilingSnapshot {
    TilingSnapshot(rows: rows, displays: context.displays, gaps: context.gaps)
  }
}
