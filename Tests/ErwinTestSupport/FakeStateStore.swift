import ErwinCore

@testable import ErwinServer

/// A `StateStore` that remembers every state it was given.
@MainActor
package final class FakeStateStore: StateStore {
  package private(set) var saved: [SavedState] = []

  package init() {}

  package func save(_ state: SavedState) {
    saved.append(state)
  }
}
