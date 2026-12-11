import ErwinCore

/// A window carried onto the workspace on screen on another display.
extension WorkspaceController {
  /// What the carry starts from, read before the window changes display: the two displays
  /// involved, their windows in their slots, and the window where it is.
  struct CarryStart {
    let displays: Set<DisplayKey>
    let slots: [Placement]
    let window: Placement?
  }

  func carryStart(of windowID: WindowID, to number: Int, in rows: DisplayRows) -> CarryStart {
    var displays: Set = [rows.focusedKey]
    if let target = rows.location(ofNumber: number) { displays.insert(rows.keys[target.position]) }
    return CarryStart(
      displays: displays, slots: tiling(rows).restingPlacements(on: displays),
      window: context.currentPlacements(of: [windowID]).first)
  }

  /// The window travels into its slot there, landing last, while that display makes room and
  /// the one it left closes the gap, over `animations.retile`. `nil` where it jumps instead: a
  /// zero duration, a scrolling layout on either display, or a window with no slot there (a
  /// floated one).
  func carryAcross(_ windowID: WindowID, from start: CarryStart, rows: DisplayRows) -> Transition? {
    let duration = Duration.milliseconds(context.config.animations.retile)
    guard duration > .zero, let window = start.window,
      !rows.entries.contains(where: { start.displays.contains($0.key) && $0.row.current.scrolls })
    else { return nil }
    let slots = tiling(rows).restingPlacements(on: start.displays)
    guard let slot = slots.first(where: { $0.id == windowID }) else { return nil }
    return Transition(
      carrying: window, into: slot.frame, retiling: start.slots, to: slots, duration: duration)
  }

  private func tiling(_ rows: DisplayRows) -> TilingSnapshot {
    TilingSnapshot(rows: rows, displays: context.displays, gaps: context.gaps)
  }
}
