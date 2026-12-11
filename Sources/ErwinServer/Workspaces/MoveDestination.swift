import ErwinCore

/// The focused window and the workspace `window move-to-workspace` sends it to, seen from the
/// window's display: the index of the window's workspace there, the number of the target and its
/// index there (`nil` on another display), and the index shown there.
struct MoveDestination {
  let windowID: WindowID
  let target: WorkspaceTarget
  let source: Int
  let number: Int
  let index: Int?
  let shown: Int
}
