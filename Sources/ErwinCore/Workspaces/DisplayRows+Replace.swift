extension DisplayRows {
  /// As the tab shown in a tab group does (see `Workspace.replace`). A new window already on a
  /// workspace (reported before its replacement) leaves it for the old one's place.
  @discardableResult
  package mutating func replace(_ old: WindowID, with new: WindowID) -> Bool {
    guard old != new, location(holding: old) != nil else { return false }
    replaceInDepartures(old, with: new)
    if let place = location(holding: new) { self[place.position][place.index].remove(new) }
    guard let place = location(holding: old) else { return false }
    return self[place.position][place.index].replace(old, with: new)
  }
}
