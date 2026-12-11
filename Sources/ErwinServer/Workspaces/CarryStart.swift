import ErwinCore

/// What a carry onto another display starts from, read before the window changes display: the
/// display it leaves and the one it goes to, their windows in their slots, and the window where
/// it is.
struct CarryStart {
  let source: DisplayKey
  let target: DisplayKey
  let slots: [Placement]
  let window: Placement

  var displays: Set<DisplayKey> { [source, target] }
}
