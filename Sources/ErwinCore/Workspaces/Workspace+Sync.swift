extension Workspace {
  /// Makes `eligible` exactly the set of members that aren't hidden and `hiding` the set of
  /// hidden ones. Windows in neither are dropped, the others keep their order and their flags.
  /// New ones are inserted as a block after the focused window in the order given, except those
  /// in `floating`, which join floating at the end. Returns whether anything changed.
  @discardableResult
  package mutating func sync(
    eligible: [WindowID], hiding: Set<WindowID> = [], floating: Set<WindowID> = []
  ) -> Bool {
    let wanted = Set(eligible)
    var changed = false
    // An app's windows, hidden in list order, come back in reverse: each finds its page as it left it.
    for windowID in hidden.reversed() where !hiding.contains(windowID) {
      changed = true
      if !wanted.contains(windowID) || !show(windowID) { remove(windowID) }
    }
    for windowID in members
    where hiding.contains(windowID) && !flags(of: windowID).contains(.hidden) {
      hide(windowID)
      changed = true
    }
    for windowID in members where !wanted.contains(windowID) && !hiding.contains(windowID) {
      remove(windowID)
      changed = true
    }
    var insertionPoint = insertionIndex
    for windowID in eligible where !holds(windowID) {
      if floating.contains(windowID) {
        insert(windowID, flagged: .floating, before: nil)
      } else {
        insertionPoint = place(windowID, atSlotIndex: openingIndex(at: insertionPoint)) + 1
      }
      changed = true
    }
    refitView()
    return changed
  }
}
