/// Which current window is each window of a state written in another boot: window IDs name other
/// windows there, so a window is found by its app, and only when that is unambiguous.
package enum WindowMatch {
  /// The current window for each saved window that has one: the app (`bundleID`) has exactly one
  /// window in the arrangement and exactly one standard window now. An app with several windows
  /// on either side is left out: which is which can't be told without the titles, which are never
  /// matched on.
  package static func byApp(saved: SavedState, current: [WindowInfo]) -> [WindowID: WindowID] {
    let savedByApp = savedWindowsByApp(saved)
    let currentByApp = currentWindowsByApp(current)
    var matches: [WindowID: WindowID] = [:]
    for (bundleID, savedIDs) in savedByApp {
      guard savedIDs.count == 1, let savedID = savedIDs.first,
        let currentIDs = currentByApp[bundleID], currentIDs.count == 1,
        let currentID = currentIDs.first
      else { continue }
      matches[savedID] = currentID
    }
    return matches
  }

  /// The saved windows to wait for: the one window of an app that has no window now. It gets its
  /// place when the app opens one. An app with a window now that wasn't matched, because it has
  /// several, isn't waited for: its windows are there already, and which is which can't be told.
  package static func waitingByApp(
    saved: SavedState, current: [WindowInfo]
  ) -> [WindowID: String] {
    let currentByApp = currentWindowsByApp(current)
    var waiting: [WindowID: String] = [:]
    for (bundleID, savedIDs) in savedWindowsByApp(saved) {
      guard savedIDs.count == 1, let savedID = savedIDs.first, currentByApp[bundleID] == nil
      else { continue }
      waiting[savedID] = bundleID
    }
    return waiting
  }

  private static func savedWindowsByApp(_ saved: SavedState) -> [String: [WindowID]] {
    let bundleIDs = Dictionary(
      (saved.apps ?? []).compactMap { app in app.bundleID.map { (app.id, $0) } },
      uniquingKeysWith: { first, _ in first })
    var byApp: [String: [WindowID]] = [:]
    for windowID in saved.placedWindows {
      if let bundleID = bundleIDs[windowID] { byApp[bundleID, default: []].append(windowID) }
    }
    return byApp
  }

  private static func currentWindowsByApp(_ current: [WindowInfo]) -> [String: [WindowID]] {
    var byApp: [String: [WindowID]] = [:]
    for window in current where window.kind == .standard {
      if let bundleID = window.bundleID { byApp[bundleID, default: []].append(window.id) }
    }
    return byApp
  }
}
