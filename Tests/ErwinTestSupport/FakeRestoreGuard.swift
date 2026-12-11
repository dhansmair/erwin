@testable import ErwinServer

/// A `RestoreGuard` that remembers what it was told, in order.
@MainActor
package final class FakeRestoreGuard: RestoreGuard {
  package enum Call: Equatable, Sendable {
    case starting
    case finished
  }

  package private(set) var calls: [Call] = []

  package init() {}

  package func restoreStarting() {
    calls.append(.starting)
  }

  package func restoreFinished() {
    calls.append(.finished)
  }
}
