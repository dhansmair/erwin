import CoreGraphics

/// What was learned of the widths a workspace's windows allow. Not saved: an erwind that starts
/// learns them again at a window's first placement.
package struct LearnedWidths: Equatable, Sendable {
  private var windows: [WindowID: TiledWindow] = [:]
  /// Windows whose app reported a size it then didn't keep: learning from them again would only
  /// repeat the mistake, a retile each time.
  private var distrusted: Set<WindowID> = []

  package init(_ windows: [TiledWindow] = []) {
    self.windows = Dictionary(windows.map { ($0.id, $0) }) { _, last in last }
  }

  package func window(_ windowID: WindowID) -> TiledWindow {
    windows[windowID] ?? TiledWindow(windowID)
  }

  /// Learns from a placement of `windowID` (see `TiledWindow.learningWidth`). Returns whether
  /// what is known of it changed.
  mutating func learn(
    _ windowID: WindowID, asked: CGRect, landed: CGRect, in area: CGRect, gaps: LayoutGaps
  ) -> Bool {
    guard !distrusted.contains(windowID) else { return false }
    let old = window(windowID)
    let learned = old.learningWidth(asked: asked, landed: landed, in: area, gaps: gaps)
    guard learned != old else { return false }
    windows[windowID] = learned
    return true
  }

  /// The window is asked for its column's width again, and learned from anew.
  mutating func reset(_ windowID: WindowID) {
    windows[windowID] = nil
  }

  mutating func distrust(_ windowID: WindowID) {
    windows[windowID] = nil
    distrusted.insert(windowID)
  }

  /// The window left the workspace.
  mutating func forget(_ windowID: WindowID) {
    windows[windowID] = nil
    distrusted.remove(windowID)
  }

  mutating func replace(_ old: WindowID, with new: WindowID) {
    windows[new] = windows.removeValue(forKey: old).map {
      TiledWindow(new, minWidth: $0.minWidth, maxWidth: $0.maxWidth)
    }
    if distrusted.remove(old) != nil { distrusted.insert(new) }
  }

  /// `windowID` arrives with what was learned of it on `other`.
  mutating func adopt(_ windowID: WindowID, from other: LearnedWidths) {
    windows[windowID] = other.windows[windowID]
    if other.distrusted.contains(windowID) { distrusted.insert(windowID) }
  }
}
