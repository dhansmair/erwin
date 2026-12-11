import ErwinCore

/// A window carried onto the workspace on screen on another display.
extension WorkspaceController {
  /// What the carry starts from, read before the window changes display: the display it leaves
  /// and the one it goes to, their windows in their slots, and the window where it is.
  struct CarryStart {
    let source: DisplayKey
    let target: DisplayKey?
    let slots: [Placement]
    let window: Placement?

    var displays: Set<DisplayKey> { Set([source] + (target.map { [$0] } ?? [])) }
  }

  func carryStart(of windowID: WindowID, to number: Int, in rows: DisplayRows) -> CarryStart {
    let target = rows.location(ofNumber: number).map { rows.keys[$0.position] }
    let displays = Set([rows.focusedKey] + (target.map { [$0] } ?? []))
    return CarryStart(
      source: rows.focusedKey, target: target, slots: tiling(rows).restingPlacements(on: displays),
      window: context.currentPlacements(of: [windowID]).first)
  }

  /// The window travels into its slot there, landing last, while that display makes room and
  /// the one it left closes the gap, over `animations.retile`. `nil` where it jumps instead: a
  /// zero duration, a scrolling layout on either display, or a window with no slot there (a
  /// floated one).
  func carryAcross(_ windowID: WindowID, from start: CarryStart, rows: DisplayRows) -> Transition? {
    let duration = Duration.milliseconds(context.config.animations.retile)
    guard duration > .zero, let window = start.window,
      let source = context.display(for: start.source),
      let target = start.target.flatMap(context.display(for:)),
      !rows.entries.contains(where: { start.displays.contains($0.key) && $0.row.current.scrolls })
    else { return nil }
    let slots = tiling(rows).restingPlacements(on: start.displays)
    guard let slot = slots.first(where: { $0.id == windowID }) else { return nil }
    return Transition(
      carrying: window, from: source, into: slot.frame, on: target, retiling: start.slots,
      to: slots, duration: duration)
  }

  private func tiling(_ rows: DisplayRows) -> TilingSnapshot {
    TilingSnapshot(rows: rows, displays: context.displays, gaps: context.gaps)
  }
}
