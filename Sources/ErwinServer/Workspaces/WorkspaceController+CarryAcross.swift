import ErwinCore

/// A window carried onto a workspace on another display.
extension WorkspaceController {
  /// What a carry of `windowID` to workspace `number` on another display starts from, read
  /// before the window changes display, if it is carried at all (`carriedWindow`) and that
  /// workspace doesn't scroll: into its slot there if the workspace is `shown`, else to its
  /// parking spot there, unless that display has a display beside it (whose switches are
  /// instant, so the window would cross all of it). `nil` otherwise, before anything is read for
  /// it.
  func carryStart(
    of windowID: WindowID, to number: Int, shown: Bool, wasOnScreen: Bool, in rows: DisplayRows
  ) -> CarryStart? {
    guard let arriving = displayCarriedTo(number, in: rows), shown || arriving.neighbours.isEmpty,
      let carried = carriedWindow(windowID, wasOnScreen: wasOnScreen, in: rows)
    else { return nil }
    let tiled = context.tiling(of: rows).restingPlacements(on: [carried.source.key, arriving.key])
    return CarryStart(
      source: carried.source, target: arriving,
      others: context.currentPlacements(of: tiled.map(\.id)), window: carried.window,
      duration: .milliseconds(context.config.animations.retile), parks: !shown)
  }

  /// The window travels across, landing last, while the display it left closes the gap: into its
  /// slot on a workspace on screen there, which makes room, or where it floats there, or to its
  /// parking spot there past that display's free edge, its workspace not on screen
  /// (`start.parks`). `nil` if it has no such end.
  func carryAcross(_ windowID: WindowID, from start: CarryStart, rows: DisplayRows) -> Transition? {
    let tiling = context.tiling(of: rows)
    let slots = tiling.restingPlacements(on: start.displays)
    let end =
      start.parks
      ? tiling.parkingPlacement(of: windowID, from: start.window.frame)?.frame
      : slots.first(where: { $0.id == windowID })?.frame
        ?? tiling.floatingFrame(of: windowID, from: start.window.frame)
    guard let end else { return nil }
    return Transition(
      carrying: start.window, from: start.source, into: end, on: start.target,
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
    guard displayCarriedTo(number, in: rows)?.neighbours.isEmpty == true,
      let carried = carriedWindow(windowID, wasOnScreen: wasOnScreen, in: rows)
    else { return nil }
    return SlideCarry(window: carried.window, from: carried.source)
  }

  /// The display of workspace `number`, if a window can be carried onto it: it doesn't scroll.
  private func displayCarriedTo(_ number: Int, in rows: DisplayRows) -> DisplayInfo? {
    guard let target = rows.location(ofNumber: number),
      !rows[target.position][target.index].scrolls
    else { return nil }
    return context.display(for: rows.keys[target.position])
  }

  /// The window and the display it leaves, if it is carried onto another display at all: it
  /// `wasOnScreen` and is seen (tiled, or floating with its app not hidden), its workspace
  /// doesn't scroll, and `animations.retile` isn't zero (with it zero, windows going to another
  /// display jump, whichever way).
  private func carriedWindow(
    _ windowID: WindowID, wasOnScreen: Bool, in rows: DisplayRows
  ) -> (window: Placement, source: DisplayInfo)? {
    guard context.config.animations.retile > 0, wasOnScreen, rows.focused.current.shows(windowID),
      !rows.focused.current.scrolls, let source = context.display(for: rows.focusedKey),
      let window = context.currentPlacements(of: [windowID]).first
    else { return nil }
    return (window, source)
  }
}
