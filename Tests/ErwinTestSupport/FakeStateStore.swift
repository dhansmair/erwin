import ErwinCore

@testable import ErwinServer

/// A `StateStore` that remembers every state it was given.
@MainActor
package final class FakeStateStore: StateStore {
  package private(set) var saved: [SavedState] = []
  /// Whether a save is kept; while not, saves are refused and not recorded.
  package var isWritable = true

  package init() {}

  package func save(_ state: SavedState) -> Bool {
    guard isWritable else { return false }
    saved.append(state)
    return true
  }
}
