import ErwinCore

/// The workspace notice follows the model, as the menu bar item does: whatever brings another
/// workspace to the focused display names it. The focus moving to another display alone shows
/// nothing: with focus following the mouse, every crossing of the pointer would.
extension WindowManager {
  func announceWorkspace(since old: DisplayRows) {
    guard config.workspaces.showsNotice, state == .running else { return }
    let number = rows.focused.number(at: rows.focused.currentIndex)
    guard let before = old.position(of: rows.focusedKey).map({ old[$0] }),
      number != before.number(at: before.currentIndex)
    else { return }
    // The overview shows which workspace is current itself, and a display that went away moves
    // the focus without anyone asking for another workspace.
    guard !isOverviewOnScreen, !holdsWorkspaceNotice, display(for: old.focusedKey) != nil else {
      return
    }
    guard let display = focusedDisplay else { return }
    let text = config.workspaces.names[number] ?? "Workspace \(number)"
    screenNotice?.show(text, in: display.visibleFrame)
  }
}
