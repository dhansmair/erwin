extension Workspace {
  /// The tiled window the focus goes to once `windowID` leaves its slot: the one after it on its
  /// page, which moves into its place, or the one before. With the page gone, it is the window last
  /// used on the page before, or after. A hidden window keeps the successor it had; any other
  /// without a slot has none.
  package func successor(of windowID: WindowID) -> WindowID? {
    guard let index = windows.firstIndex(of: windowID) else {
      return hiddenSuccessors[windowID].flatMap { tiles($0) ? $0 : nil }
    }
    let pages = layout.bound.pages(of: windows, states: layoutStates)
    guard let number = pages.firstIndex(where: { $0.contains(index) }) else { return nil }
    let page = pages[number]
    if page.count > 1 { return windows[index + 1 < page.upperBound ? index + 1 : index - 1] }
    guard let beside = [number - 1, number + 1].first(where: pages.indices.contains) else {
      return nil
    }
    let others = windows[pages[beside]]
    return orderOfUse.whenUsing(windowID).first(where: others.contains) ?? others.first
  }
}
