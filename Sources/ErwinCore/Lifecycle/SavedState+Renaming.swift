extension SavedState {
  /// Every window the arrangement places: on a workspace, or floated on none.
  package var placedWindows: [WindowID] {
    var seen = Set<WindowID>()
    return (numberedWorkspaces.flatMap(\.workspace.allWindows) + floated.sorted())
      .filter { seen.insert($0).inserted }
  }

  /// The state for another boot's windows: each window `matches` names becomes its current
  /// window, on its workspace and in its order; every other window is gone, as a closed one is.
  /// Where a matched window was before erwind first moved it isn't kept: that was another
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
  /// The workspace with each window `renamed` gives a window for, in the same order, and without
  /// the others. Its windows, focus and layout carry over; the layout's state (the main column's
  /// width, the strip's columns), where its windows floated and its view start afresh.
  func renaming(_ renamed: (WindowID) -> WindowID?) -> SavedState.SavedWorkspace {
    var workspace = self
    workspace.windows = windows.compactMap(renamed)
    workspace.members = members?.compactMap(renamed)
    workspace.floating = floating?.compactMap { member in
      renamed(member.id).map { SavedState.FloatingMember(id: $0, frame: nil) }
    }
    workspace.floatingWindows = nil
    workspace.focused = focused.flatMap(renamed)
    workspace.focusedFloating = focusedFloating.flatMap(renamed)
    workspace.used = used?.compactMap(renamed)
    workspace.firstVisible = nil
    workspace.viewEnd = nil
    workspace.layoutStates = nil
    workspace.mainRatio = nil
    workspace.rowWeights = nil
    workspace.sizes = nil
    workspace.grid = nil
    return workspace
  }
}
