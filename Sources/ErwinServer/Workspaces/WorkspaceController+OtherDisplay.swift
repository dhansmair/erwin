import ErwinCore

/// Sending a window to a workspace on another display.
extension WorkspaceController {
  /// Sends a window to workspace `number` on another display. If that workspace is on screen
  /// there, the window is carried into its slot (`carryAcross`), or a floated one goes to the
  /// same place there; otherwise it is carried to its parking spot on that display, or parks
  /// there at once. With `follow`, that display becomes the focused one and slides to the
  /// workspace, carrying the window over the slide (`slideCarry`). Returns `nil` if the window
  /// couldn't be moved.
  func moveToOtherDisplay(
    _ windowID: WindowID, number: Int, follow: Bool, model: inout Model
  ) -> [Effect]? {
    let wasOnScreen =
      model.rows.focused.index(showing: windowID) == model.rows.focused.currentIndex
    let leftDisplay = model.rows.focusedKey
    model.rows = context.rowsRememberingFloatingFrames(model.rows)
    let start = carryStart(of: windowID, to: number, wasOnScreen: wasOnScreen, in: model.rows)
    let isShown = model.rows.location(ofNumber: number).map {
      $0.index == model.rows[$0.position].currentIndex
    }
    let along =
      follow && isShown == false
      ? slideCarry(of: windowID, to: number, wasOnScreen: wasOnScreen, in: model.rows) : nil
    guard model.rows.moveWindow(windowID, toNumber: number),
      let target = model.rows.location(ofNumber: number)
    else {
      context.log.warning(
        "window moving failed - \(context.name(of: windowID)) - not moved to workspace \(number)")
      return nil
    }
    let isOnScreen = target.index == model.rows[target.position].currentIndex
    let focus: [Effect] = follow || wasOnScreen ? [.focusCurrentWorkspace] : []
    // With `follow` to a workspace not on screen, the window comes over its slide instead.
    if let start, isOnScreen || !follow,
      let carry = carryAcross(windowID, from: start, rows: model.rows)
    {
      if follow { model.focusDisplay(holding: number) }
      return [.animate(carry)] + focus
    }
    let slides = follow && !isOnScreen
    if follow { model.focusDisplay(holding: number) }
    let direction: ScrollDirection =
      target.index > model.rows.focused.currentIndex ? .next : .prev
    if slides, let along {
      return show(target.index, direction: direction, carrying: along, model: &model) + focus
    }
    var effects: [Effect] = isOnScreen ? [] : [context.parking([windowID], in: model.rows)]
    if slides { effects += show(target.index, direction: direction, model: &model) }
    // The windows left behind close the gap; a reconcile of the target display would cut
    // its slide short.
    effects.append(slides ? .reconcile(displays: [leftDisplay]) : .reconcile())
    return effects + focus
  }
}
