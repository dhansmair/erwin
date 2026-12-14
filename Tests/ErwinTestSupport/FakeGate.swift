import ErwinCore
import ErwinServer

@MainActor
package final class FakeGate: AccessibilityGate {
  package var isTrusted: Bool
  package var probe = AccessFacts.Probe.allowed
  package var isScreenLocked = false
  package let changes: AsyncStream<Void>
  private let continuation: AsyncStream<Void>.Continuation

  package init(isTrusted: Bool) {
    self.isTrusted = isTrusted
    (changes, continuation) = AsyncStream.makeStream(of: Void.self)
  }

  package var facts: AccessFacts {
    AccessFacts(isTrusted: isTrusted, probe: probe, isScreenLocked: isScreenLocked)
  }

  package func prompt() {}

  /// What macOS posts when a grant is switched in System Settings.
  package func announceChange() { continuation.yield() }
}
