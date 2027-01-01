import ErwinCore

/// `window focus` and `window move` by where the windows are, and `window swap` along the list.
extension TilingController {
  func focus(_ side: Side, model: inout Model) throws(Refusal) -> Decision {
    let workspace = model.rows.focused.current
    let slots = context.focusedArrangement(in: model.rows)
    // A floating window counts as being where the tiled one behind it is, as for the slots.
    let origin = workspace.placesWindows ? workspace.focused : workspace.lastFocused
    let placements =
      workspace.placesWindows ? slots : context.currentPlacements(of: workspace.shownFloating)
    guard let origin else { throw .declined("no window to focus") }
    guard let windowID = workspace.window(side, of: origin, among: placements) else {
      throw .message("there is no window on that side")
    }
    model.rows.focused.current.setFocus(windowID)
    return Decision(effects: scroll(from: slots, model.rows) + [.focus(windowID)])
  }

  func move(_ side: Side, model: inout Model) throws(Refusal) -> Decision {
    try refuseWhileFocusedFloats(model)
    guard let windowID = model.rows.focused.current.focused else {
      throw .declined("no tiled window is focused")
    }
    let slots = context.focusedArrangement(in: model.rows)
    let outcome = model.rows.focused.current.move(windowID, side, among: slots)
    if let refusal = Refusal(outcome) { throw refusal }
    return retiled(from: slots, model.rows, over: swapDuration)
  }

  func swap(_ target: ListTarget, model: inout Model) throws(Refusal) -> Decision {
    try refuseWhileFocusedFloats(model)
    guard model.rows.focused.current.count >= 2 else {
      throw .declined("need at least two tiled windows to swap")
    }
    guard let windowID = model.rows.focused.current.focused else {
      throw .declined("no tiled window is focused")
    }
    let slots = context.focusedArrangement(in: model.rows)
    let outcome = model.rows.focused.current.swap(windowID, target)
    if let refusal = Refusal(outcome) { throw refusal }
    return retiled(from: slots, model.rows, over: swapDuration)
  }
}
