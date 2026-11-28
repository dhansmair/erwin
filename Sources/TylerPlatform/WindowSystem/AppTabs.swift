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
    groups = TabGroups(listing: listing(), main: main)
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
    let opened = groups.mainChanged(to: windowID)
    if !windows.contains(windowID) {
      windows.track(window, as: windowID, ownedBy: processID)
      _ = groups.holds(created: windowID)
      for failure in bridge.observe(window: window, processID: processID) {
        Self.log.warning(
          "window observing failed - #\(windowID.rawValue) - won't update live: "
            + String(describing: failure))
      }
    }
    return opened
  }

  /// A focus or the app coming to the front, after which merged windows are looked for. Returns
  /// whether a burst opened.
  mutating func open() -> Bool { groups.open() }

  /// Whether the destroyed window goes unreported for now, or for good if it was a hidden tab.
  mutating func holds(destroyed windowID: WindowID) -> Bool {
    groups.holds(destroyed: windowID)
  }

  /// Whether a focus on the window waits until its group has settled.
  mutating func defersFocus(on windowID: WindowID?) -> Bool {
    guard let windowID, groups.isHidden(windowID) else { return false }
    isFocusDeferred = true
    return true
  }

  /// Whether a focus waited, to be read again now.
  mutating func takeDeferredFocus() -> Bool {
    defer { isFocusDeferred = false }
    return isFocusDeferred
  }

  /// What the burst did, as reports.
  mutating func settle(windows: inout TrackedWindows) -> [AppConnection.Report] {
    let changes = groups.settle(listing(), tracked: Set(windows.ids))
    return changes.compactMap { change in
      switch change {
      case .replaced(let old, let new):
        let info = windows.read(new, by: reader)
        Self.log.info(
          "tab shown - \(WindowInfo.logName(new, info)) - in place of #\(old.rawValue)")
        return info.map { .replaced(old, $0) }
      case .created(let windowID):
        return windows.read(windowID, by: reader).map(AppConnection.Report.created)
      case .destroyed(let windowID):
        return .destroyed(windowID)
      case .tabbed(let windowID):
        Self.log.info(
          "window tabbed - \(WindowInfo.logName(windowID, windows.lastRead(of: windowID))) - "
            + "it joined a tab group")
        return .tabbed(windowID)
      }
    }
  }

  private func listing() -> TabGroups.Listing {
    var listing = TabGroups.Listing()
    for window in bridge.windows(of: application) {
      guard let windowID = bridge.windowID(of: window) else { continue }
      listing.windows.insert(windowID)
      listing.tabCounts[windowID] = bridge.tabCount(of: window)
      listing.frames[windowID] = bridge.frame(of: window)
    }
    return listing
  }
}
