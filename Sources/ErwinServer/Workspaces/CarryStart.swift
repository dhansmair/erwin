import ErwinCore

/// What a carry onto another display starts from, read before the window changes display: the
/// display it leaves and the one it goes to, the tiled windows of both where they are (a window
/// out of its slot then gets a track into it, as a reconcile would put it there), the window
/// itself, how long the carry takes, and whether it ends where it rests on a workspace on screen
/// there (its slot, or where it floats) or at its parking spot there, its workspace not on screen.
struct CarryStart {
  let source: DisplayInfo
  let target: DisplayInfo
  let others: [Placement]
  let window: Placement
  let duration: Duration
  let parks: Bool

  var displays: Set<DisplayKey> { [source.key, target.key] }
}
