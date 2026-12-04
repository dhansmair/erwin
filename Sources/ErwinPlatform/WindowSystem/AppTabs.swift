import ApplicationServices
import ErwinCore
import ErwinRuntime

/// One app's native tab groups, read from Accessibility: it keeps the hidden tabs among the
/// tracked windows without reporting them, and turns what `TabGroups` makes of a burst of
/// notifications into reports. Its connection asks it before reporting any window.
@MainActor
struct AppTabs {
  private static let log = ErwinLog(category: "ax")

  private let bridge: AXBridge
  private let reader: WindowReader
  private let application: AXUIElement
  private let processID: pid_t
  private var groups = TabGroups()
  /// Reads of the app's windows that failed in a row, for the burst waiting to be settled.
  private var failedReads = 0
  /// A focus that waits until its burst has settled: on a hidden tab, which may be a tab moved
  /// out, or on a window first seen, which may be a tab taking another's place.
  private var deferredFocus: WindowID?

  init(bridge: AXBridge, reader: WindowReader, application: AXUIElement, processID: pid_t) {
    self.bridge = bridge
    self.reader = reader
    self.application = application
    self.processID = processID
  }

  /// What the app lists when its connection opens.
  mutating func start(listed: [(id: WindowID, element: AXUIElement)]) {
    var listing = TabGroups.Listing()
    for (windowID, window) in listed {
      listing.windows.insert(windowID)
      listing.tabCounts[windowID] = bridge.tabCount(of: window)
    }
    groups = TabGroups(listing: listing)
  }

  func isHidden(_ windowID: WindowID) -> Bool { groups.isHidden(windowID) }

  /// Whether nothing about the window is reported for now: a hidden tab, or a window first seen
  /// in a burst still open.
  func isWithheld(_ windowID: WindowID) -> Bool {
    groups.isHidden(windowID) || groups.holds(created: windowID)
  }

  /// The app's main window changed: it may be a tab shown in another's place.
  mutating func mainChanged(to windowID: WindowID) { groups.mainChanged(to: windowID) }

  /// Whether a window just tracked goes unreported until the burst settles.
  mutating func holds(firstSeen windowID: WindowID) -> Bool { groups.holds(firstSeen: windowID) }

  /// Opens a burst, unless one is open: a main window change or a window destroyed, either of which
  /// may be a tab shown. Returns whether one opened.
  mutating func open() -> Bool { groups.open() }

  /// A window created, after which it waits for a burst only where it can matter: in an app with a
  /// tab group, a new tab may be created before it is main, and where a window is unlisted, it may
  /// be back (leaving full screen creates a transient window, TextEdit). Anywhere else a burst
  /// would hold every window, sheet and dialog until a read of the app's windows. Returns whether
  /// a burst opened.
  mutating func windowCreated(among windows: TrackedWindows) -> Bool {
    (groups.hasGroups || windows.hasUnlisted) && groups.open()
  }

  /// A focus or the app coming to the front, after which merged windows are looked for: only
  /// where it can matter, as settling reads the app's windows. A window first seen may be a new
  /// tab (Finder reports its focus first); a merge needs two windows, or a group; a window unlisted
  /// may be back from another Space, and is read again only then. Returns whether a burst opened.
  mutating func focusChanged(on windowID: WindowID?, among windows: TrackedWindows) -> Bool {
    let isFirstSeen = windowID.map { !windows.contains($0) } ?? false
    let shownWindows = windows.ids.count { !groups.isHidden($0) }
    guard isFirstSeen || shownWindows > 1 || !groups.hidden.isEmpty || windows.hasUnlisted else {
      return false
    }
    return groups.open()
  }

  /// Whether the destroyed window goes unreported for now, or for good if it was a hidden tab.
  mutating func holds(destroyed windowID: WindowID, frame: CGRect?) -> Bool {
    groups.holds(destroyed: windowID, frame: frame)
  }

  /// Whether a focus on the window isn't reported now: it waits until its burst has settled, or
  /// is dropped on a hidden tab with no burst open, which nothing would settle. A focus reported
  /// now replaces one waiting.
  mutating func defersFocus(on windowID: WindowID?) -> Bool {
    guard let windowID, groups.isHidden(windowID) || groups.holds(created: windowID) else {
      deferredFocus = nil
      return false
    }
    guard groups.isSettling else {
      Self.log.info("window focus dropped - #\(windowID.rawValue) - it is a hidden tab")
      deferredFocus = nil
      return true
    }
    deferredFocus = windowID
    groups.focused(windowID)
    return true
  }

  mutating func takeDeferredFocus() -> WindowID? {
    defer { deferredFocus = nil }
    return deferredFocus
  }

  /// What the burst did, as reports, or `nil` if the app's windows couldn't be read, to be tried
  /// again after `readRetryDelay`. Reads only what the decision needs: after most focus changes,
  /// the list of windows alone.
  mutating func settle(windows: inout TrackedWindows) -> [AppConnection.Report]? {
    guard groups.isSettling else { return [] }
    let hasNewMain = groups.hasNewMain
    guard let listed = bridge.readListedWindows(of: application) else {
      return readFailed(windows: &windows, hasNewMain: hasNewMain)
    }
    let listedIDs = Set(listed.map(\.id))
    guard !isShort(listed: listedIDs) else { return nil }
    failedReads = 0
    let toRead = groups.windowsToRead(listed: listedIDs)
    var now = TabGroups.Listing(windows: listedIDs)
    for (windowID, window) in listed where toRead.contains(windowID) {
      now.tabCounts[windowID] = bridge.tabCount(of: window)
    }
    let framesToRead = groups.framesToRead(listed: listedIDs)
    for (windowID, window) in listed where framesToRead.contains(windowID) {
      now.frames[windowID] = bridge.frame(of: window)
    }
    let ids = windows.ids
    let frames = ids.compactMap { id in windows.lastRead(of: id).map { (id, $0.frame) } }
    let placed = ids.compactMap { id in windows.placedFrame(of: id).map { (id, $0) } }
    let tracked = TabGroups.Tracked(
      ids: Set(ids), frames: Dictionary(uniqueKeysWithValues: frames),
      placed: Dictionary(uniqueKeysWithValues: placed))
    var reports: [AppConnection.Report] = []
    let changes = groups.settle(now, tracked: tracked)
    Self.log.debug(
      "tabs settled - pid \(processID) - listed \(Self.numbers(now.windows)), counts "
        + "\(now.tabCounts.map { "#\($0.key.rawValue): \($0.value)" }.sorted()), changes \(changes)"
    )
    let marked = markListed(now.windows, among: ids, windows: &windows, besides: changes)
    for change in changes {
      if let report = report(for: change, windows: &windows) { reports.append(report) }
    }
    reports += marked.map(AppConnection.Report.updated)
    if hasNewMain, let focused = focusedWindow(among: windows) { reports.append(.focused(focused)) }
    return reports
  }

  /// Marks each window as listed by the app or not, whatever the tab groups made of the read, so
  /// a window the app doesn't show gives up its slot even when what it is was guessed wrong.
  /// Returns those whose mark changed and that `changes` doesn't report already. A read that
  /// lists nothing while the app has windows marks nothing: more likely short (an app busy with a
  /// new tab, `macos-behaviour.md`) than the whole app gone to another Space.
  private func markListed(
    _ listed: Set<WindowID>, among ids: [WindowID], windows: inout TrackedWindows,
    besides changes: [TabGroups.Change]
  ) -> [WindowInfo] {
    guard !listed.isEmpty || ids.isEmpty else { return [] }
    let reported = Set(
      changes.flatMap { change -> [WindowID] in
        switch change {
        case .replaced(let old, let new): [old, new]
        case .created(let id), .destroyed(let id), .tabbed(let id): [id]
        }
      })
    let shown = ids.filter { !groups.isHidden($0) }
    return windows.noteListed(listed, among: shown).filter { !reported.contains($0.id) }
  }

  private static func numbers(_ windows: Set<WindowID>) -> String {
    windows.map { "#\($0.rawValue)" }.sorted().joined(separator: " ")
  }

  /// An app busy with a new tab can fail to list its windows (Finder, macOS 27.2), and taking that
  /// for an app without windows took the next new tab for a window of its own.
  static let readRetryDelay = Duration.milliseconds(100)
  static let readAttempts = 5

  /// Whether a read that worked comes up short, to be tried again after `readRetryDelay`: it
  /// doesn't list a window first seen in the burst that became main or has the focus, which the
  /// app may list a moment later (Finder, Ghostty and TextEdit notify of a new tab or the next one
  /// before listing it; #153). A tab opened in the background is neither, and never listed. After
  /// `readAttempts` such a window is taken as it is.
  private mutating func isShort(listed now: Set<WindowID>) -> Bool {
    guard groups.isMissingAWindowInFront(listed: now), failedReads + 1 < Self.readAttempts else {
      return false
    }
    failedReads += 1
    Self.log.info(
      "tabs settling postponed - pid \(processID) - a window first seen isn't listed yet, "
        + "attempt \(failedReads)")
    return true
  }

  private mutating func readFailed(windows: inout TrackedWindows, hasNewMain: Bool)
    -> [AppConnection.Report]?
  {
    failedReads += 1
    guard failedReads >= Self.readAttempts else {
      Self.log.info(
        "tabs settling postponed - pid \(processID) - its windows couldn't be read, "
          + "attempt \(failedReads)")
      return nil
    }
    failedReads = 0
    Self.log.warning(
      "tabs settling given up - pid \(processID) - its windows couldn't be read "
        + "\(Self.readAttempts) times; what the burst held is reported as it is")
    var reports = groups.giveUp().compactMap { report(for: $0, windows: &windows) }
    if hasNewMain, let focused = focusedWindow(among: windows) { reports.append(.focused(focused)) }
    return reports
  }

  /// The window the frontmost app has focused, read after its main window changed: clicking a tab
  /// in one of its windows that wasn't main sends only main window changes, no focus change
  /// (Ghostty, measured), and the focus would stay on the other window.
  private func focusedWindow(among windows: TrackedWindows) -> WindowID? {
    guard reader.workspace.frontmostProcessID == processID,
      let focused = bridge.focusedWindow(of: application).flatMap(bridge.windowID),
      windows.contains(focused), !groups.isHidden(focused)
    else { return nil }
    return focused
  }

  /// The app quit: what the burst held, reported without asking it.
  mutating func abandon() -> [AppConnection.Report] {
    groups.abandon().compactMap { change in
      guard case .destroyed(let windowID) = change else { return nil }
      Self.log.info("window forgetting - \(WindowInfo.logName(windowID, nil)) - its app quit")
      return .destroyed(windowID)
    }
  }

  private mutating func report(for change: TabGroups.Change, windows: inout TrackedWindows)
    -> AppConnection.Report?
  {
    switch change {
    case .replaced(let old, let new):
      let oldName = WindowInfo.logName(old, windows.lastRead(of: old))
      guard let info = windows.read(new, by: reader) else {
        // The old tab is hidden all the same; the new one is reported once it can be read.
        Self.log.warning(
          "tab shown dropped - #\(new.rawValue) - in place of \(oldName): the read failed")
        groups.reportFailed(new)
        return .tabbed(old)
      }
      Self.log.info("tab shown - \(WindowInfo.logName(new, info)) - in place of \(oldName)")
      return .replaced(old, info)
    case .created(let windowID):
      guard let info = windows.read(windowID, by: reader) else {
        Self.log.warning("window opening dropped - #\(windowID.rawValue) - the read failed")
        groups.reportFailed(windowID)
        return nil
      }
      Self.log.info(
        "window opened - \(WindowInfo.logName(windowID, info)) - at \(info.frame.logDescription), "
          + "\(info.kind)")
      return .created(info)
    case .destroyed(let windowID):
      // Forgotten when its close was held, so only its number is left to name it by.
      Self.log.info("window forgetting - \(WindowInfo.logName(windowID, nil)) - it was destroyed")
      return .destroyed(windowID)
    case .tabbed(let windowID):
      Self.log.info(
        "window tabbed - \(WindowInfo.logName(windowID, windows.lastRead(of: windowID))) - "
          + "it joined a tab group")
      return .tabbed(windowID)
    }
  }
}
