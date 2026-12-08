import ErwinCore

/// `window focus next|prev --within`: the walk going on to another workspace.
extension WorkspaceController {
  /// Focuses `window` on workspace `number`, which comes into view as `workspace focus` brings
  /// it, sliding the way the walk goes.
  func enter(
    _ window: WindowID, onWorkspace number: Int, going target: ListTarget, model: inout Model
  ) throws(Refusal) -> Decision {
    guard let location = model.rows.location(ofNumber: number) else {
      throw .error("workspace \(number) does not exist")
    }
    model.rows[location.position].setFocus(window)
    let direction: WorkspaceTarget = target == .prev ? .prev : .next
    return Decision(effects: try show(number: number, going: direction, model: &model).effects)
  }
}
