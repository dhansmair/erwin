extension SavedState {
  /// Every window the arrangement places: on a workspace, or floated on none.
  package var placedWindows: [WindowID] {
    var seen = Set<WindowID>()
    return (numberedWorkspaces.flatMap(\.workspace.allWindows) + floated.sorted())
      .filter { seen.insert($0).inserted }
  }

  /// The state for another boot's windows: each window `matches` names becomes its current
  /// window, with its place, focus and layout state; every other window is gone, as a closed one
  /// is. Where a matched window was before erwind first moved it isn't kept: that was another
  /// window's frame.
  package func carriedOver(by matches: [WindowID: WindowID]) -> SavedState {
    var state = self
    let renamed: (WindowID) -> WindowID? = { matches[$0] }
    state.displays = displays?.map { saved in
      var saved = saved
      saved.workspaces = saved.workspaces.map { $0.renaming(renamed) }
      return saved
    }
    state.workspaces = workspaces?.map { $0.renaming(renamed) }
    state.floated = floated.compactMap(renamed)
    state.seen = seen?.compactMap(renamed)
    state.originalFrames = []
    state.apps = apps?.compactMap { app in
      renamed(app.id).map { WindowApp(id: $0, processID: app.processID, bundleID: app.bundleID) }
    }
    return state
  }
}

extension SavedState.SavedWorkspace {
  /// The workspace with each window `renamed` gives a window for, and without the others, which
  /// leave their layout states as a closed window does.
  func renaming(_ renamed: (WindowID) -> WindowID?) -> SavedState.SavedWorkspace {
    var states = self.states
    var remaining = allWindows
    for windowID in allWindows where renamed(windowID) == nil {
      states.remove(windowID, from: allWindows.filter { remaining.contains($0) || $0 == windowID })
      remaining.removeAll { $0 == windowID }
    }
    states.strip = StripLayoutState(
      sizes: Dictionary(
        states.strip.sizes.compactMap { windowID, size in renamed(windowID).map { ($0, size) } },
        uniquingKeysWith: { first, _ in first }))
    func id(_ windowID: WindowID?) -> WindowID? { windowID.flatMap(renamed) }
    func member(_ member: SavedState.FloatingMember) -> SavedState.FloatingMember? {
      renamed(member.id).map { SavedState.FloatingMember(id: $0, frame: member.frame) }
    }
    var workspace = self
    workspace.windows = windows.compactMap(renamed)
    workspace.members = members?.compactMap(renamed)
    workspace.floating = floating?.compactMap(member)
    workspace.floatingWindows = floatingWindows?.compactMap(member)
    workspace.focused = id(focused)
    workspace.focusedFloating = id(focusedFloating)
    workspace.firstVisible = id(firstVisible)
    workspace.layoutStates = states
    workspace.sizes = nil
    return workspace
  }
}
