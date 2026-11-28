extension DisplayRows {
  /// As the tab shown in a tab group does (see `Workspace.replace`).
  @discardableResult
  package mutating func replace(_ old: WindowID, with new: WindowID) -> Bool {
    guard let place = location(holding: old), location(holding: new) == nil else {
      return false
    }
    return self[place.position][place.index].replace(old, with: new)
  }
}
