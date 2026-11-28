import ApplicationServices
import TylerCore
import TylerRuntime

/// One app's native tab groups, read from Accessibility: it keeps the hidden tabs among the
/// tracked windows without reporting them, and turns what `TabGroups` makes of a burst of
/// notifications into reports. Its connection asks it before reporting any window.
@MainActor
struct AppTabs {
  private static let log = TylerLog(category: "ax")

  private let bridge: AXBridge
  private let reader: WindowReader
  private let application: AXUIElement
  private let processID: pid_t
  private var groups = TabGroups()
  /// A focus on a hidden tab, read again once its group has settled: it may be a tab moved out.
  private var isFocusDeferred = false

  init(bridge: AXBridge, reader: WindowReader, application: AXUIElement, processID: pid_t) {
    self.bridge = bridge
    self.reader = reader
    self.application = application
    self.processID = processID
  }

  /// What the app lists when its connection opens, and its main window.
  mutating func start() {
    let main = bridge.element(kAXMainWindowAttribute, of: application).flatMap(bridge.windowID)
    var listing = TabGroups.Listing()
    for (windowID, window) in listedWindows() {
      listing.windows.insert(windowID)
      listing.tabCounts[windowID] = bridge.tabCount(of: window)
    }
    groups = TabGroups(listing: listing, main: main)
  }

  func isHidden(_ windowID: WindowID) -> Bool { groups.isHidden(windowID) }

  /// The app's main window changed to `window`, which may be a tab shown in another's place: one
  /// not tracked yet (a new tab, whose `AXWindowCreated` comes next) is tracked now, unreported.
  /// Returns whether a burst opened, to be settled once its notifications are in.
  mutating func mainChanged(to window: AXUIElement, windows: inout TrackedWindows) -> Bool {
    guard let windowID = bridge.windowID(of: window) else {
      Self.log.info("main window change dropped - pid \(processID) - it has no window number")
      return false
    }
    let isNew = !windows.contains(windowID)
    if isNew {
      let failures = windows.track(
        window, as: windowID, ownedBy: processID, observingWith: bridge)
      for failure in failures {
        Self.log.warning(
          "window observing failed - #\(windowID.rawValue) - won't update live: "
            + String(describing: failure))
      }
    }
    return groups.mainChanged(to: windowID, isNew: isNew)
  }

  /// A focus or the app coming to the front, after which merged windows are looked for. Returns
  /// whether a burst opened.
  mutating func open() -> Bool { groups.open() }

  /// Whether the window created waits for its burst to settle.
  func holds(created windowID: WindowID) -> Bool { groups.holds(created: windowID) }

  /// Whether the destroyed window goes unreported for now, or for good if it was a hidden tab.
  mutating func holds(destroyed windowID: WindowID, frame: CGRect?) -> Bool {
    groups.holds(destroyed: windowID, frame: frame)
  }

  mutating func defersFocus(on windowID: WindowID?) -> Bool {
    guard let windowID, groups.isHidden(windowID) else { return false }
    isFocusDeferred = true
    return true
  }

  mutating func takeDeferredFocus() -> Bool {
    defer { isFocusDeferred = false }
    return isFocusDeferred
  }

  /// What the burst did, as reports. Reads only what the decision needs: after most focus
  /// changes, the list of windows alone.
  mutating func settle(windows: inout TrackedWindows) -> [AppConnection.Report] {
    let listed = listedWindows()
    let toRead = groups.windowsToRead(listed: Set(listed.map(\.id)))
    var now = TabGroups.Listing(windows: Set(listed.map(\.id)))
    for (windowID, window) in listed where toRead.contains(windowID) {
      now.tabCounts[windowID] = bridge.tabCount(of: window)
      now.frames[windowID] = bridge.frame(of: window)
    }
    let ids = windows.ids
    let frames = ids.compactMap { id in windows.lastRead(of: id).map { (id, $0.frame) } }
    let tracked = TabGroups.Tracked(
      ids: Set(ids), frames: Dictionary(uniqueKeysWithValues: frames))
    return groups.settle(now, tracked: tracked).compactMap { report(for: $0, windows: &windows) }
  }

  private func report(for change: TabGroups.Change, windows: inout TrackedWindows)
    -> AppConnection.Report?
  {
    switch change {
    case .replaced(let old, let new):
      let info = windows.read(new, by: reader)
      Self.log.info("tab shown - \(WindowInfo.logName(new, info)) - in place of #\(old.rawValue)")
      return info.map { .replaced(old, $0) }
    case .created(let windowID):
      let info = windows.read(windowID, by: reader)
      Self.log.info("window opened - \(WindowInfo.logName(windowID, info)) - after a tab change")
      return info.map(AppConnection.Report.created)
    case .destroyed(let windowID):
      Self.log.info("window forgetting - #\(windowID.rawValue) - it was destroyed")
      return .destroyed(windowID)
    case .tabbed(let windowID):
      Self.log.info(
        "window tabbed - \(WindowInfo.logName(windowID, windows.lastRead(of: windowID))) - "
          + "it joined a tab group")
      return .tabbed(windowID)
    }
  }

  private func listedWindows() -> [(id: WindowID, element: AXUIElement)] {
    bridge.windows(of: application).compactMap { element in
      bridge.windowID(of: element).map { (id: $0, element: element) }
    }
  }
}
