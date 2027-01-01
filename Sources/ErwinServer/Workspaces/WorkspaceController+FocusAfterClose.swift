import ErwinCore

extension WorkspaceController {
  /// The focus goes to `closed`'s successor in its workspace, whatever the app picks. Called while
  /// the lists still hold `closed`. A floated window, or the last one, has none: the workspace's
  /// own focus, or none, is what is left. An app can stop listing the window before it closes, and
  /// it has given up its slot by then.
  func focusedWindowClosed(_ closed: FocusedWindow, model: inout Model) -> [Effect] {
    guard context.isTiling(model), closed.leftTheChoiceToMacOS(isGone: true),
      let location = model.rows.location(holding: closed.id)
    else { return [] }
    let workspace = model.rows[location.position][location.index]
    let successor = workspace.successor(of: closed.id)
    guard successor != nil || workspace.shows(closed.id) else {
      context.log.debug("window focus not handed on - #\(closed.id.rawValue) - it was hidden")
      return []
    }
    model.focusDisplay(at: location.position)
    guard let successor else {
      let left = model.rows[location.position].current.lastFocused
      return left != nil && context.registry.focusedID == left ? [] : [.focusCurrentWorkspace]
    }
    model.recordFocus(successor)
    guard context.registry.focusedID != successor else { return [] }
    context.log.info(
      "window focus handed on - "
        + "\(WindowInfo.logName(successor, context.registry.window(withID: successor))) - "
        + "the focused window closed")
    return [.focusCurrentWorkspace]
  }
}
