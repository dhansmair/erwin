/// Windows sent away and moved back.
extension Workspace {
  /// Adds a window that comes back: to the place it was sent away from, if it was sent from
  /// here, and into `tall`'s master section if it left it; else as `insert` does.
  @discardableResult
  package mutating func insertReturning(_ windowID: WindowID) -> Bool {
    guard !holds(windowID) else { return false }
    guard let returning = departures.returnPlace(of: windowID, among: windows) else {
      return insert(windowID)
    }
    let count = count
    _ = place(windowID, atSlotIndex: returning.index, isReturning: true)
    if returning.isInMainSection {
      update(\.tall) { state, _ in state.growMainSection(of: count) }
    }
    refitView()
    return true
  }

  /// Removes a window sent to another workspace; a tiled one leaves its place behind, to come
  /// back to (`insertReturning`). Leaving `tall`'s master section shrinks it whatever the layout
  /// (`TallLayoutState.remove`), so the return grows it back whatever the layout.
  @discardableResult
  package mutating func sendAway(_ windowID: WindowID) -> Bool {
    if let index = windows.firstIndex(of: windowID) {
      departures.leave(
        windowID, from: windows,
        isInMainSection: index < layoutStates.tall.mainCount(for: windows.count))
    }
    return takeOut(windowID)
  }

  package mutating func forgetDeparture(of windowID: WindowID) {
    departures.forget(windowID)
    if !holds(windowID) { layoutStates.forgetPlace(of: windowID) }
  }

  package mutating func replaceInDepartures(_ old: WindowID, with new: WindowID) {
    departures.replace(old, with: new)
    if !holds(old) { layoutStates.replaceAway(old, with: new) }
  }
}
