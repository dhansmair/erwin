extension DisplayRows {
  /// `new` takes `old`'s place on its workspace, as the tab shown in a tab group does (see
  /// `Workspace.replace`). Returns whether `old` was on a workspace and `new` on none.
  @discardableResult
  package mutating func replace(_ old: WindowID, with new: WindowID) -> Bool {
    guard let place = location(holding: old), location(holding: new) == nil else {
      return false
    }
    return self[place.position][place.index].replace(old, with: new)
  }
}
