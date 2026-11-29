// `kinds`: what `WindowKind.classify` reads about each window (role, subrole, title-bar buttons),
// with whether its size can be set, next to the kind erwind gave it. For a window erwin tiles
// that it shouldn't, or the other way round.

import AppKit
import ApplicationServices

/// Leaves titles out: `erwin window list` maps an id to its title.
func kinds(_ given: [String]) throws(UsageError) {
  guard given.count <= 1 else { throw UsageError("kinds [window-id]") }
  var windows = Accessibility.windows()
  if let first = given.first {
    guard let windowID = CGWindowID(first), let window = windows[windowID] else {
      throw UsageError("no window \(first) (see `erwin window list`)")
    }
    windows = [windowID: window]
  }
  let erwin = ErwinWindows.load()
  if erwin.isEmpty { print("(erwind didn't answer: the erwin column is empty)") }
  let rows = windows.map { windowID, window in
    KindRow(windowID: windowID, window: window, erwinKind: erwin[Int(windowID)]?.kind)
  }
  let header = [
    "id", "app", "role", "subrole", "buttons", "resizable", "size", "app hidden", "erwin",
  ]
  printColumns(
    [header] + rows.sorted { ($0.app, $0.windowID) < ($1.app, $1.windowID) }.map(\.cells))
}

private struct KindRow {
  let windowID: CGWindowID
  let app: String
  let cells: [String]

  init(windowID: CGWindowID, window: AXUIElement, erwinKind: String?) {
    self.windowID = windowID
    var pid = pid_t(0)
    let running =
      AXUIElementGetPid(window, &pid) == .success
      ? NSRunningApplication(processIdentifier: pid) : nil
    app = running?.localizedName ?? (pid == 0 ? "?" : "pid \(pid)")
    let buttons = [
      (kAXCloseButtonAttribute, "close"), (kAXMinimizeButtonAttribute, "minimize"),
      (kAXFullScreenButtonAttribute, "full-screen"),
    ]
    .filter { Accessibility.value($0.0, of: window) != nil }.map(\.1)
    var isResizable = DarwinBoolean(false)
    let resizable =
      AXUIElementIsAttributeSettable(window, kAXSizeAttribute as CFString, &isResizable)
        != .success ? "?" : isResizable.boolValue ? "yes" : "no"
    let size = Accessibility.size(of: window).map { "\(Int($0.width))x\(Int($0.height))" }
    cells = [
      "\(windowID)", app,
      Accessibility.value(kAXRoleAttribute, of: window) as? String ?? "-",
      Accessibility.value(kAXSubroleAttribute, of: window) as? String ?? "-",
      buttons.isEmpty ? "-" : buttons.joined(separator: ","),
      resizable, size ?? "?", running.map { $0.isHidden ? "yes" : "no" } ?? "?", erwinKind ?? "-",
    ]
  }
}

private func printColumns(_ rows: [[String]]) {
  let widths = rows[0].indices.map { column in rows.map { $0[column].count }.max() ?? 0 }
  for row in rows {
    let padded = zip(row, widths).map { $0.padding(toLength: $1, withPad: " ", startingAt: 0) }
    print(padded.joined(separator: "  ").trimmingCharacters(in: .whitespaces))
  }
}
