/// For each hidden window, the window the focus would have gone to from its slot: an app can stop
/// listing a window just before it closes, on either side of focusing its next one.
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
