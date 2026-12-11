/// Which current window is each window of a state written in another boot: window IDs name other
/// windows there, so a window is found by its app, and only when that is unambiguous.
package enum WindowMatch {
  /// The current window for each saved window that has one: the app (`bundleID`) has exactly one
  /// window in the arrangement and exactly one standard window now. An app with several windows
  /// on either side is left out: which is which can't be told without the titles, which are never
  /// matched on.
  package static func byApp(saved: SavedState, current: [WindowInfo]) -> [WindowID: WindowID] {
    let bundleIDs = Dictionary(
      (saved.apps ?? []).compactMap { app in app.bundleID.map { (app.id, $0) } },
      uniquingKeysWith: { first, _ in first })
    var savedByApp: [String: [WindowID]] = [:]
    for windowID in saved.placedWindows {
      if let bundleID = bundleIDs[windowID] { savedByApp[bundleID, default: []].append(windowID) }
    }
    var currentByApp: [String: [WindowID]] = [:]
    for window in current where window.kind == .standard {
      if let bundleID = window.bundleID { currentByApp[bundleID, default: []].append(window.id) }
    }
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
}
