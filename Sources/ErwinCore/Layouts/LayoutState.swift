/// `init()` is a new workspace's state. A state that keeps something per window updates it when
/// a window leaves the list, arrives from another workspace or trades slots with another; the
/// others needn't.
package protocol LayoutState: Codable, Equatable, Sendable {
  init()

  /// `windows` is the list the window leaves, still holding it.
  mutating func remove(_ windowID: WindowID, from windows: [WindowID])

  /// `windowID` arrived from a workspace whose state was `other`.
  mutating func adopt(_ windowID: WindowID, from other: Self)

  /// The two windows traded slots in the list.
  mutating func swap(_ first: WindowID, _ second: WindowID)
}

extension LayoutState {
  package mutating func remove(_ windowID: WindowID, from windows: [WindowID]) {}
  package mutating func adopt(_ windowID: WindowID, from other: Self) {}
  package mutating func swap(_ first: WindowID, _ second: WindowID) {}
}
