import ErwinCore

/// The notice naming the workspace a switch brought into view, with `workspaces.notice` on.
extension WorkspaceController {
  func workspaceNotice(in rows: DisplayRows) -> [Effect] {
    guard context.config.workspaces.showsNotice else { return [] }
    let number = rows.focused.number(at: rows.focused.currentIndex)
    return context.screenNotice("Workspace \(number)", on: rows.focusedKey)
  }
}
