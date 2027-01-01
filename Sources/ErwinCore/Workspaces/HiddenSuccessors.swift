/// For each window hidden with the focus, the window that took over: an app can stop listing a
/// window just before it closes, and the focus then goes where it would have gone from its slot.
struct HiddenSuccessors: Equatable, Sendable {
  private var successors: [WindowID: WindowID] = [:]

  subscript(_ hidden: WindowID) -> WindowID? { successors[hidden] }

  mutating func hid(_ windowID: WindowID, to successor: WindowID?) {
    successors[windowID] = successor
  }

  /// The window is shown again, or gone.
  mutating func forget(_ windowID: WindowID) {
    successors[windowID] = nil
  }

  mutating func replace(_ old: WindowID, with new: WindowID) {
    successors[new] = successors.removeValue(forKey: old)
    successors = successors.mapValues { $0 == old ? new : $0 }
  }
}
