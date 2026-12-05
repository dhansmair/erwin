import ErwinCore

@testable import ErwinServer

/// An `OverviewPresenter` that remembers what it showed and how it was closed, and sends what a
/// test picks in it.
@MainActor
package final class FakeOverviewPresenter: OverviewPresenter {
  package let events: AsyncStream<OverviewEvent>
  private let continuation: AsyncStream<OverviewEvent>.Continuation
  /// Whether erwind has the Screen Recording permission.
  package var canTakePictures = true
  package private(set) var shown: [OverviewScene] = []
  /// Each close: the card it closed into, or `nil` back out to the current workspaces.
  package private(set) var hidden: [Int?] = []
  package private(set) var permissionPrompts = 0

  package init() {
    (events, continuation) = AsyncStream.makeStream()
  }

  package var isShown: Bool { shown.count > hidden.count }

  package func show(_ scene: OverviewScene) throws(OverviewFailure) {
    guard canTakePictures else {
      permissionPrompts += 1
      throw .noScreenRecording
    }
    shown.append(scene)
  }

  package func hide(into number: Int?) {
    hidden.append(number)
  }

  package func send(_ event: OverviewEvent) {
    continuation.yield(event)
  }
}
