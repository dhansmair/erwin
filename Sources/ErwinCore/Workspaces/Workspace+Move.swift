extension Workspace {
  /// Takes in a window moved here from `source` and focuses it. A tiled window goes in after the
  /// focused one, keeping its layout state; a floating one goes last, still floating, with where
  /// it floats.
  mutating func receive(_ windowID: WindowID, from source: Workspace) {
    if source.tiles(windowID) {
      insert(windowID)
      adopt(windowID, from: source.layoutStates)
    } else {
      append(member: windowID, of: source)
    }
    setFocus(windowID)
  }
}
