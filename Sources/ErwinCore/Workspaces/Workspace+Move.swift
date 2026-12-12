extension Workspace {
  /// Takes in a window moved here from `source` and focuses it, keeping its layout state (a full
  /// strip column). A tiled window goes back to its place if it was sent away from here, else in after
  /// the focused one; a floating one goes last, still floating, with where it floats, and keeps
  /// its state for when it is tiled again.
  mutating func receive(_ windowID: WindowID, from source: Workspace) {
    if source.tiles(windowID) {
      insertReturning(windowID)
      adopt(windowID, from: source.layoutStates)
    } else {
      append(member: windowID, of: source)
      layoutStates.adopt(windowID, from: source.layoutStates)
    }
    setFocus(windowID)
  }
}
