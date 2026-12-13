import CoreGraphics
import ErwinCore

@testable import ErwinServer

/// An `OverviewPresenter` that remembers what it showed, how a swipe drew it and how it was
/// closed, and sends what a test picks in it.
@MainActor
package final class FakeOverviewPresenter: OverviewPresenter {
  package let events: AsyncStream<OverviewEvent>
  private let continuation: AsyncStream<OverviewEvent>.Continuation
  /// Whether erwind has the Screen Recording permission.
  package var canTakePictures = true
  package private(set) var shown: [OverviewScene] = []
  /// Each close: the card it closed into, or `nil` back out to the current workspaces.
  package private(set) var hidden: [Int?] = []
  package private(set) var prepared: [OverviewScene] = []
  /// Each progress a swipe drew.
  package private(set) var tracked: [Double] = []
  package private(set) var settled: [OverviewMotion] = []
  /// Each scene it was told of while shown, its current workspaces changed.
  package private(set) var refreshed: [OverviewScene] = []
  /// Each position a sideways swipe moved the highlight to.
  package private(set) var highlighted: [Double] = []
  /// Each card selected.
  package private(set) var selected: [Int] = []
  /// A view a card was scrolled to: the workspace, the view's offset, and whether it settled.
  package struct ScrolledCard: Equatable {
    package let number: Int
    package let offset: CGFloat
    package let isSettling: Bool
  }

  /// Each view a card was scrolled to.
  package private(set) var scrolledCards: [ScrolledCard] = []
  package private(set) var permissionPrompts = 0
  /// On screen, or settling there.
  package private(set) var isShown = false

  package init() {
    (events, continuation) = AsyncStream.makeStream()
  }

  package func askForScreenRecording() {
    permissionPrompts += 1
  }

  package func show(_ scene: OverviewScene) {
    shown.append(scene)
    isShown = true
  }

  package func hide(into number: Int?) {
    hidden.append(number)
    isShown = false
  }

  package func prepare(_ scene: OverviewScene) {
    prepared.append(scene)
  }

  package func track(_ progress: Double) {
    tracked.append(progress)
  }

  package func settle(_ motion: OverviewMotion) {
    settled.append(motion)
    isShown = motion.end == 1
  }

  package func refresh(_ scene: OverviewScene) {
    refreshed.append(scene)
  }

  package func highlight(_ position: Double, on display: DisplayKey) {
    highlighted.append(position)
  }

  package func select(_ number: Int) {
    selected.append(number)
  }

  package func scrollCard(_ number: Int, to offset: CGFloat, isSettling: Bool) {
    scrolledCards.append(ScrolledCard(number: number, offset: offset, isSettling: isSettling))
  }

  package func send(_ event: OverviewEvent) {
    continuation.yield(event)
  }
}
