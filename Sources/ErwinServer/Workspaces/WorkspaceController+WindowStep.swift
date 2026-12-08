import ErwinCore

/// `window focus next|prev --within`: the walk going on to another workspace.
extension WorkspaceController {
  /// Focuses `window` on workspace `number`, which comes into view as `workspace focus` brings
  /// it, sliding the way the walk goes. The window itself is focused, not whichever the
  /// workspace would pick, so a failed focus is the command's error and keeps a tab selected
  /// after it from switching in a window behind (#244).
  func enter(
    _ window: WindowID, onWorkspace number: Int, going target: ListTarget, model: inout Model
  ) throws(Refusal) -> Decision {
    guard let location = model.rows.location(ofNumber: number),
      let direction = WorkspaceTarget(stepping: target)
    else { throw .error("workspace \(number) does not exist") }
    model.rows[location.position].setFocus(window)
    let view = try bringIntoView(number, going: direction, model: &model)
    return Decision(effects: view.effects + [.focus(window)])
  }
}
