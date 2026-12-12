@testable import ErwinServer

/// A `Notifier` that remembers what it posted.
@MainActor
package final class FakeNotifier: Notifier {
  /// The failure notices; the summary of a start is in `startSummaries`, so a test about a failure
  /// doesn't also see it.
  package private(set) var posted: [Notice] = []
  package private(set) var startSummaries: [String] = []
  package private(set) var withdrawn: [String] = []

  package init() {}

  package func post(_ notice: Notice) {
    if notice.key == Notice.startKey {
      startSummaries.append(notice.body)
    } else {
      posted.append(notice)
    }
  }

  package func withdraw(_ key: String) {
    withdrawn.append(key)
  }
}
