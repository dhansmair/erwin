import CoreGraphics
import ErwinCore
import ErwinProtocol

extension WindowManager {
  // MARK: - Placing windows

  /// Whether tiling runs: permission has been granted and tiling is on.
  var isTiling: Bool { state == .running && tilingEnabled }

  /// The configured space around and between tiled windows, the same on every workspace.
  var gaps: LayoutGaps { LayoutGaps(config.gaps) }

  /// Where tiling puts each window now, on the connected displays.
  var tiling: TilingSnapshot {
    TilingSnapshot(rows: rows, displays: connectedDisplays, gaps: gaps)
  }

  /// Places windows and returns how many could not be placed. The registry takes where they
  /// landed at once: the apps report it only after the current event or command is done, and a
  /// decision made before that (a command right after a slide it ended) would read the frames
  /// from before.
  @discardableResult
  func place(_ placements: [Placement]) -> Int {
    let placed = mover.place(placements, known: registry)
    learnWidths(asked: placements, landed: placed.landed)
    return recordLanded(placed)
  }

  /// Places the frames of a step of a slide or a swipe, which teach no widths: learning one there
  /// would change the view under the motion.
  @discardableResult
  func placeStep(_ placements: [Placement]) -> Int {
    recordLanded(mover.place(placements, known: registry))
  }

  func recordLanded(_ placed: WindowMover.Placed) -> Int {
    registry.record(placed.landed)
    return placed.failures
  }

  /// How the log names `windowID`: its number, app and title, from the registry.
  func named(_ windowID: WindowID) -> String {
    WindowInfo.logName(windowID, registry.window(withID: windowID))
  }

  func requestFocus(_ windowID: WindowID) throws(WindowSystemError) {
    let expectsEvent = registry.focusedID != windowID
    try mover.focus(windowID, known: registry)
    guard expectsEvent else { return }
    interpreter.expectFocus(of: windowID)
    focusRequest.note(windowID)
  }

  /// The reply to a command that did what it was asked: `summary`, if any, followed by what went
  /// wrong on the way, so a failed placement or focus never hides what the command did.
  func outcome(_ summary: String?, _ setbacks: Setbacks) -> Response {
    var parts = summary.map { [$0] } ?? []
    let unplaced = setbacks.unplaced
    if unplaced > 0 {
      parts.append("\(unplaced) window\(unplaced == 1 ? "" : "s") could not be placed")
    }
    if let unfocused = setbacks.unfocused { parts.append(unfocused) }
    return parts.isEmpty ? .ok : .message(parts.joined(separator: "; "))
  }
}
