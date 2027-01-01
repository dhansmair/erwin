/// The windows of a workspace that had the focus, the last one first.
struct OrderOfUse: Equatable, Sendable {
  private(set) var windows: [WindowID] = []
  /// `windows` before the focus last moved.
  private var previous: [WindowID] = []

  /// The order while `windowID` had the focus, if it has it or had it last. An app's focus can
  /// reach erwind before the close it answers, and moves a window to the front that the user may
  /// have used long ago.
  func whenUsing(_ windowID: WindowID) -> [WindowID] {
    previous.first == windowID ? previous : windows
  }

  mutating func use(_ windowID: WindowID, at place: Int = 0) {
    if place == 0, windows.first != windowID { previous = windows }
    windows.removeAll { $0 == windowID }
    windows.insert(windowID, at: min(place, windows.count))
  }

  mutating func remove(_ windowID: WindowID) {
    windows.removeAll { $0 == windowID }
  }

  mutating func replace(_ old: WindowID, with new: WindowID) {
    windows = windows.map { $0 == old ? new : $0 }
    previous = previous.map { $0 == old ? new : $0 }
  }
}
