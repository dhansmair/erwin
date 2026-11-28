import TylerCore

/// The server's picture of which windows exist. Applying events is idempotent, because the
/// Accessibility API can report a window's first move before (or twice after) its creation.
struct WindowRegistry: Sendable {
  private var storage: [WindowID: WindowInfo] = [:]
  private var order: [WindowID] = []
  private(set) var focusedID: WindowID?

  /// Windows in the order they were first seen, with `isFocused` derived from `focusedID`.
  var windows: [WindowInfo] {
    order.compactMap { windowID in
      storage[windowID].map { window in
        var copy = window
        copy.isFocused = windowID == focusedID
        return copy
      }
    }
  }

  /// One window as last reported. `isFocused` is not derived here; use `windows` for that.
  func window(withID windowID: WindowID) -> WindowInfo? {
    storage[windowID]
  }

  /// The window `event` is about, as it was before the event. A new window isn't known yet.
  func window(before event: WindowEvent) -> WindowInfo? {
    switch event {
    case .updated(let updated): storage[updated.id]
    case .focused(let windowID?), .destroyed(let windowID), .tabbed(let windowID),
      .replaced(let windowID, _):
      storage[windowID]
    case .created, .updatedTogether, .focused(nil): nil
    }
  }

  /// Replaces everything with `snapshot`. Focus follows the window flagged `isFocused`.
  mutating func replaceAll(_ snapshot: [WindowInfo]) {
    storage = [:]
    order = []
    focusedID = nil
    for window in snapshot {
      upsert(window)
      if window.isFocused { focusedID = window.id }
    }
  }

  mutating func apply(_ event: WindowEvent) {
    switch event {
    case .created(let window), .updated(let window):
      upsert(window)
    case .updatedTogether(let windows):
      for window in windows { upsert(window) }
    case .destroyed(let windowID), .tabbed(let windowID):
      storage[windowID] = nil
      order.removeAll { $0 == windowID }
      if focusedID == windowID { focusedID = nil }
    case .replaced(let old, let new):
      replace(old, with: new)
    case .focused(let windowID):
      // Stored even if the window isn't known yet: its `created` event may still be on the way.
      focusedID = windowID
    }
  }

  /// Where tylerd's placements landed, read back from the apps: the frames they report a moment
  /// later. Windows it doesn't know are left out.
  mutating func record(_ landed: [Placement]) {
    for placement in landed {
      storage[placement.id]?.frame = placement.frame
    }
  }

  /// The new window takes the old one's place in the order, and the focus if it had it.
  private mutating func replace(_ old: WindowID, with new: WindowInfo) {
    storage[old] = nil
    storage[new.id] = new
    order.removeAll { $0 == new.id }
    if let index = order.firstIndex(of: old) {
      order[index] = new.id
    } else {
      order.append(new.id)
    }
    if focusedID == old { focusedID = new.id }
  }

  private mutating func upsert(_ window: WindowInfo) {
    if storage.updateValue(window, forKey: window.id) == nil {
      order.append(window.id)
    }
  }
}
