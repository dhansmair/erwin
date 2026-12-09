extension DisplayRows {
  /// A window that closed leaves no place behind on any workspace.
  package mutating func forgetDeparture(of windowID: WindowID) {
    forEachWorkspace { $0.forgetDeparture(of: windowID) }
  }

  /// A tab group shows another tab: the placeholders on every workspace follow it, both the
  /// window's own and those that come after it.
  mutating func replaceInDepartures(_ old: WindowID, with new: WindowID) {
    forEachWorkspace { $0.replaceInDepartures(old, with: new) }
  }

  private mutating func forEachWorkspace(_ change: (inout Workspace) -> Void) {
    for position in entries.indices {
      for index in self[position].indices { change(&self[position][index]) }
    }
  }
}
