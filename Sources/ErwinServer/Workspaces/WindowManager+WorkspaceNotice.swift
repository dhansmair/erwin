import ErwinCore

/// The workspace notice follows the model, as the menu bar item does: whatever brings another
/// workspace to the focused display, or focuses another display, names the workspace now shown.
extension WindowManager {
  func announceWorkspace(since old: DisplayRows) {
    guard config.workspaces.showsNotice, state == .running else { return }
    let number = rows.focused.number(at: rows.focused.currentIndex)
    guard
      rows.focusedKey != old.focusedKey
        || number != old.focused.number(at: old.focused.currentIndex)
    else { return }
    // The overview shows which workspace is current itself, and a display that went away moves
    // the focus without anyone asking for another workspace.
    guard !isOverviewOnScreen, !holdsWorkspaceNotice, display(for: old.focusedKey) != nil else {
      return
    }
    guard let display = focusedDisplay else { return }
    screenNotice?.show("Workspace \(number)", in: display.visibleFrame)
  }
}
