import ErwinCore

/// A window carried onto a workspace on another display.
extension WorkspaceController {
  /// What a carry of `windowID` to workspace `number` starts from, read before the window
  /// changes display, if it is carried at all (`carriedWindow`) and that workspace is on screen
  /// on another display, not scrolling. `nil` otherwise, before anything is read for it.
  func carryStart(
    of windowID: WindowID, to number: Int, wasOnScreen: Bool, in rows: DisplayRows
  ) -> CarryStart? {
    guard let target = rows.location(ofNumber: number),
      target.index == rows[target.position].currentIndex, !rows[target.position].current.scrolls,
      let arriving = context.display(for: rows.keys[target.position]),
      let carried = carriedWindow(windowID, wasOnScreen: wasOnScreen, in: rows)
    else { return nil }
    let tiled = context.tiling(of: rows).restingPlacements(on: [carried.source.key, arriving.key])
    return CarryStart(
      source: carried.source, target: arriving,
      others: context.currentPlacements(of: tiled.map(\.id)), window: carried.window,
      duration: .milliseconds(context.config.animations.retile))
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

  /// The carry of `windowID` into workspace `number` on another display, not on screen there,
  /// that slides into view with it (`--follow`), read before the window changes display: if it
  /// is carried at all (`carriedWindow`), that workspace doesn't scroll, and the display it goes
  /// to slides (no display beside it, where the switch is instant). `nil` otherwise: the window
  /// parks there and comes in with its workspace.
  func slideCarry(
    of windowID: WindowID, to number: Int, wasOnScreen: Bool, in rows: DisplayRows
  ) -> SlideCarry? {
    guard let target = rows.location(ofNumber: number),
      !rows[target.position][target.index].scrolls,
      context.display(for: rows.keys[target.position])?.neighbours.isEmpty == true,
      let carried = carriedWindow(windowID, wasOnScreen: wasOnScreen, in: rows)
    else { return nil }
    return SlideCarry(window: carried.window, from: carried.source)
  }

  /// The window and the display it leaves, if it is carried onto another display at all: it
  /// `wasOnScreen` and is tiled, its workspace doesn't scroll, and `animations.retile` isn't
  /// zero (with it zero, windows going to another display jump, whichever way).
  private func carriedWindow(
    _ windowID: WindowID, wasOnScreen: Bool, in rows: DisplayRows
  ) -> (window: Placement, source: DisplayInfo)? {
    guard context.config.animations.retile > 0, wasOnScreen, rows.focused.current.tiles(windowID),
      !rows.focused.current.scrolls, let source = context.display(for: rows.focusedKey),
      let window = context.currentPlacements(of: [windowID]).first
    else { return nil }
    return (window, source)
  }
}
