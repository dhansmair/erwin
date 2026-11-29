// `ax-events`: logs the Accessibility notifications of some apps, as erwind receives them, and after
// each burst what the app lists and what the window server has. This is what the measurements in
// devdocs/macos-behaviour.md (Native tabs) were taken with. Never logs titles: numbers, frames and
// app names only, so a log can go into the docs.

import AppKit
import ApplicationServices

/// The notifications erwind registers, on the app and on each window.
private let appNotifications = [
  kAXWindowCreatedNotification, kAXFocusedWindowChangedNotification,
  kAXMainWindowChangedNotification, kAXApplicationActivatedNotification,
  kAXApplicationDeactivatedNotification, kAXApplicationHiddenNotification,
  kAXApplicationShownNotification,
]
private let windowNotifications = [
  kAXUIElementDestroyedNotification, kAXMovedNotification, kAXResizedNotification,
  kAXWindowMiniaturizedNotification, kAXWindowDeminiaturizedNotification,
]

/// Set by the SIGUSR1 handler, read by the event loop: a snapshot asked for from outside, after a
/// change that sends no notification (Merge All Windows). A `sig_atomic_t` written only by the
/// handler and cleared only by the loop is what a signal handler may touch.
nonisolated(unsafe) private var isSnapshotAsked: sig_atomic_t = 0

/// One app being observed: its observer, the windows registered on, and the snapshot due.
@MainActor
private final class ObservedApp {
  let processID: pid_t
  let label: String
  let element: AXUIElement
  var observer: AXObserver?
  private var observedWindows: Set<CGWindowID> = []
  private var snapshotTimer: Timer?
  private let log: AXEventLog

  init(_ app: NSRunningApplication, log: AXEventLog) {
    processID = app.processIdentifier
    label = "\(app.localizedName ?? "?")/\(app.processIdentifier)"
    element = AXUIElementCreateApplication(app.processIdentifier)
    self.log = log
  }

  /// Registers on a window once, so its moves and closing are seen too.
  func observe(window: AXUIElement) {
    guard let observer, let windowID = Accessibility.windowID(of: window),
      observedWindows.insert(windowID).inserted
    else { return }
    let refcon = Unmanaged.passUnretained(self).toOpaque()
    for name in windowNotifications {
      AXObserverAddNotification(observer, window, name as CFString, refcon)
    }
  }

  /// A notification arrived: log it, and take a snapshot once the burst is over.
  func received(_ notification: String, element window: AXUIElement) {
    let what =
      notification == kAXUIElementDestroyedNotification
      ? (Accessibility.windowID(of: window).map { "#\($0)" } ?? "(gone)") : describe(window)
    log.line("\(label) \(notification) \(what)")
    if notification != kAXUIElementDestroyedNotification { observe(window: window) }
    snapshotTimer?.invalidate()
    snapshotTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: false) { _ in
      MainActor.assumeIsolated { self.snapshot() }
    }
  }

  /// What the app lists, and what the window server has of the app's normal windows.
  func snapshot() {
    let listed = Accessibility.value(kAXWindowsAttribute, of: element) as? [AXUIElement] ?? []
    listed.forEach(observe(window:))
    log.line(
      "\(label)   listed: "
        + (listed.isEmpty ? "none" : listed.map(describe).joined(separator: " | ")))
    let server =
      CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []
    // Strips under 60 points high (Finder's desktop, title bar helpers) aren't windows to tile.
    let rows = server.filter {
      $0[kCGWindowOwnerPID as String] as? pid_t == processID
        && $0[kCGWindowLayer as String] as? Int == 0
        && ($0[kCGWindowBounds as String] as? [String: CGFloat])?["Height"] ?? 0 >= 60
    }.map { entry -> String in
      let number = entry[kCGWindowNumber as String] as? Int ?? 0
      let isOn = entry[kCGWindowIsOnscreen as String] as? Bool == true
      let bounds = entry[kCGWindowBounds as String] as? [String: CGFloat] ?? [:]
      let frame = CGRect(
        x: bounds["X"] ?? 0, y: bounds["Y"] ?? 0, width: bounds["Width"] ?? 0,
        height: bounds["Height"] ?? 0)
      return "#\(number) \(isOn ? "on" : "off") (\(format(frame)))"
    }
    log.line("\(label)   server: " + (rows.isEmpty ? "none" : rows.joined(separator: " | ")))
  }

  /// A window as one line: number, role, frame, and the tab count, main and full screen if so.
  private func describe(_ window: AXUIElement) -> String {
    let number = Accessibility.windowID(of: window).map { "#\($0)" } ?? "#?"
    let role = Accessibility.value(kAXRoleAttribute, of: window) as? String ?? "?"
    let frame = Accessibility.origin(of: window).flatMap { origin in
      Accessibility.size(of: window).map { CGRect(origin: origin, size: $0) }
    }
    let count = tabCount(of: window)
    let isMain = Accessibility.value(kAXMainAttribute, of: window) as? Bool == true
    let isFull = Accessibility.value("AXFullScreen", of: window) as? Bool == true
    return "\(number) \(role) (\(frame.map(format) ?? "?"))"
      + (count > 1 ? " tabs=\(count)" : "") + (isMain ? " main" : "")
      + (isFull ? " fullscreen" : "")
  }

  /// As erwind counts them: a direct `AXTabGroup` child at most 50 points high is a native tab bar;
  /// a taller one is a tab view (TextEdit's settings), whose panes aren't tabs.
  private func tabCount(of window: AXUIElement) -> Int {
    let children = Accessibility.value(kAXChildrenAttribute, of: window) as? [AXUIElement] ?? []
    for child in children
    where Accessibility.value(kAXRoleAttribute, of: child) as? String == kAXTabGroupRole {
      guard (Accessibility.size(of: child)?.height ?? 0) <= 50 else { continue }
      return (Accessibility.value(kAXTabsAttribute, of: child) as? [AXUIElement])?.count ?? 1
    }
    return 1
  }
}

/// The log: one timestamped line at a time, and the apps observed.
@MainActor
private final class AXEventLog {
  let start = Date()
  let names: Set<String>
  private(set) var apps: [pid_t: ObservedApp] = [:]

  init(names: Set<String>) { self.names = names }

  func line(_ message: String) {
    print(String(format: "%8.3f  ", Date().timeIntervalSince(start)) + message)
  }

  /// Observes the app if it is one of those named and not observed yet.
  func observe(_ app: NSRunningApplication) {
    guard app.localizedName.map(names.contains) == true, apps[app.processIdentifier] == nil
    else { return }
    let observed = ObservedApp(app, log: self)
    let callback: AXObserverCallback = { _, element, notification, refcon in
      guard let refcon else { return }
      let observed = Unmanaged<ObservedApp>.fromOpaque(refcon).takeUnretainedValue()
      MainActor.assumeIsolated {
        observed.received(notification as String, element: element)
      }
    }
    var observer: AXObserver?
    guard AXObserverCreate(app.processIdentifier, callback, &observer) == .success, let observer
    else {
      line("\(observed.label) observing failed")
      return
    }
    observed.observer = observer
    apps[app.processIdentifier] = observed
    let refcon = Unmanaged.passUnretained(observed).toOpaque()
    for name in appNotifications {
      let status = AXObserverAddNotification(observer, observed.element, name as CFString, refcon)
      if status != .success {
        line("\(observed.label) refused \(name): AX error \(status.rawValue)")
      }
    }
    CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode)
    observed.snapshot()
  }
}

/// `ax-events <seconds> <app>...`: logs the named apps' notifications for `seconds`, every process
/// of each (and ones launched meanwhile), with a snapshot after each burst and on SIGUSR1.
@MainActor
func axEvents(_ arguments: [String]) throws(UsageError) {
  guard arguments.count >= 2, let seconds = Double(arguments[0]), seconds > 0 else {
    throw UsageError("ax-events <seconds> <app>...")
  }
  guard AXIsProcessTrusted() else {
    throw UsageError("no Accessibility permission for this terminal")
  }
  // Line by line, so a log written to a file can be read while it runs.
  setvbuf(stdout, nil, _IOLBF, 0)
  let app = NSApplication.shared
  app.setActivationPolicy(.accessory)
  app.finishLaunching()
  let log = AXEventLog(names: Set(arguments.dropFirst()))
  signal(SIGUSR1) { _ in isSnapshotAsked = 1 }

  log.line("logging for \(Int(seconds)) s: \(log.names.sorted().joined(separator: ", "))")
  NSWorkspace.shared.runningApplications.forEach(log.observe)
  let launches = NSWorkspace.shared.notificationCenter.addObserver(
    forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main
  ) { note in
    guard let launched = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
    else { return }
    MainActor.assumeIsolated { log.observe(launched) }
  }
  if log.apps.isEmpty { log.line("none of them runs yet; waiting for one to launch") }

  let end = Date(timeIntervalSinceNow: seconds)
  while Date() < end {
    let until = min(end, Date(timeIntervalSinceNow: 0.2))
    if let event = app.nextEvent(matching: .any, until: until, inMode: .default, dequeue: true) {
      app.sendEvent(event)
    }
    if isSnapshotAsked != 0 {
      isSnapshotAsked = 0
      log.line("snapshot asked for")
      for observed in log.apps.values.sorted(by: { $0.processID < $1.processID }) {
        observed.snapshot()
      }
    }
  }
  NSWorkspace.shared.notificationCenter.removeObserver(launches)
  log.line("done")
}
