import ErwinCore

/// A window carried onto the workspace on screen on another display.
extension WorkspaceController {
  /// What a carry of `windowID` to workspace `number` starts from, read before the window
  /// changes display, if it is carried at all: it `wasOnScreen` and is tiled there, that
  /// workspace is on screen on another display, neither display's workspace scrolls, and
  /// `animations.retile` isn't zero. `nil` otherwise, before anything is read for it.
  func carryStart(
    of windowID: WindowID, to number: Int, wasOnScreen: Bool, in rows: DisplayRows
  ) -> CarryStart? {
    let duration = Duration.milliseconds(context.config.animations.retile)
    guard duration > .zero, wasOnScreen, rows.focused.current.tiles(windowID),
      let target = rows.location(ofNumber: number),
      target.index == rows[target.position].currentIndex,
      !rows.focused.current.scrolls, !rows[target.position].current.scrolls,
      let source = context.display(for: rows.focusedKey),
      let arriving = context.display(for: rows.keys[target.position]),
      let window = context.currentPlacements(of: [windowID]).first
    else { return nil }
    let tiled = context.tiling(of: rows).restingPlacements(on: [source.key, arriving.key])
    return CarryStart(
      source: source, target: arriving, others: context.currentPlacements(of: tiled.map(\.id)),
      window: window, duration: duration)
  }

  /// The window travels into its slot there, landing last, while that display makes room and
  /// the one it left closes the gap. `nil` if it has no slot there after all.
  func carryAcross(_ windowID: WindowID, from start: CarryStart, rows: DisplayRows) -> Transition? {
    let slots = context.tiling(of: rows).restingPlacements(on: start.displays)
    guard let slot = slots.first(where: { $0.id == windowID }) else { return nil }
    return Transition(
      carrying: start.window, from: start.source, into: slot.frame, on: start.target,
      retiling: start.others, to: slots, duration: start.duration)
  }
}
