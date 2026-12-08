@testable import ErwinServer

/// A `Notifier` that remembers what it posted.
@MainActor
package final class FakeNotifier: Notifier {
  package private(set) var posted: [Notice] = []

  package init() {}

  package func post(_ notice: Notice) {
    posted.append(notice)
  }
}
