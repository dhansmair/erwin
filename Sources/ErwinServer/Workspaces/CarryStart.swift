import ErwinCore

/// What a carry onto another display starts from, read before the window changes display: the
/// display it leaves and the one it goes to, their windows in their slots, the window where it
/// is, and how long the carry takes.
struct CarryStart {
  let source: DisplayInfo
  let target: DisplayInfo
  let slots: [Placement]
  let window: Placement
  let duration: Duration

  var displays: Set<DisplayKey> { [source.key, target.key] }
}
