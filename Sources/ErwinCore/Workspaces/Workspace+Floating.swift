extension Workspace {
  /// Whether the window floats here: floated by the user, or any member in a layout that places
  /// no windows.
  package func isFloating(_ windowID: WindowID) -> Bool {
    placesWindows ? flags(of: windowID).contains(.floating) : holds(windowID)
  }

  /// Every member that floats, whether its app is hidden or not.
  package var floatingMembers: [WindowID] {
    placesWindows ? floating : members
  }

  /// The floating members that can be seen: their app isn't hidden.
  package var shownFloating: [WindowID] {
    guard placesWindows else { return members.filter { !flags(of: $0).contains(.hidden) } }
    return floating.filter { flags(of: $0) == .floating }
  }
}
