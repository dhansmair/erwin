/// `init()` is a new workspace's state. A state that keeps something per window updates it when
/// a window leaves the workspace, arrives from another or trades slots with another, and one that
/// keeps something per slot when a window takes a slot or gives one up; the others needn't.
package protocol LayoutState: Codable, Equatable, Sendable {
  init()

  /// The workspace switched to this layout, with `windows` tiled.
  mutating func begin(with windows: [WindowID])

  /// `windowID` took a slot: it opened, arrived, or is tiled or shown again. `windows` is the list
  /// it is in now.
  mutating func join(_ windowID: WindowID, in windows: [WindowID])

  /// `windowID` gives up its slot: it leaves the workspace (`remove` follows), or stays without
  /// one while it floats or is hidden. `windows` is the list it leaves, still holding it.
  mutating func leave(_ windowID: WindowID, from windows: [WindowID])

  /// `windowID` left the workspace. `windows` is the list it left, still holding it.
  mutating func remove(_ windowID: WindowID, from windows: [WindowID])

  /// `windowID` arrived from a workspace whose state was `other`.
  mutating func adopt(_ windowID: WindowID, from other: Self)

  /// The two windows traded slots in the list.
  mutating func swap(_ first: WindowID, _ second: WindowID)
}

extension LayoutState {
  package mutating func begin(with windows: [WindowID]) {}
  package mutating func join(_ windowID: WindowID, in windows: [WindowID]) {}
  package mutating func leave(_ windowID: WindowID, from windows: [WindowID]) {}
  package mutating func remove(_ windowID: WindowID, from windows: [WindowID]) {}
  package mutating func adopt(_ windowID: WindowID, from other: Self) {}
  package mutating func swap(_ first: WindowID, _ second: WindowID) {}
}
