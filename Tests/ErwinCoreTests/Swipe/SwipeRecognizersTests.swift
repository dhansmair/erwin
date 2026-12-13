import CoreGraphics
import Foundation
import Testing

@testable import ErwinCore

/// Three and four fingers bound at once, as for switching with three and the overview with four.
@Suite("SwipeRecognizers")
struct SwipeRecognizersTests {
  private func frame(_ time: TimeInterval, fingers count: Int, y along: Double) -> TouchFrame {
    TouchFrame(
      time: time, positions: (0..<count).map { CGPoint(x: 0.3 + Double($0) * 0.1, y: along) })
  }

  private func run(_ frames: [TouchFrame]) -> [SwipeUpdate] {
    var recognizers = SwipeRecognizers(fingers: [3, 4])
    return frames.flatMap { recognizers.feed($0) }
  }

  private func began(_ updates: [SwipeUpdate]) -> [SwipeGesture] {
    updates.compactMap { if case .began(let gesture, _) = $0 { gesture } else { nil } }
  }

  /// A four-finger swipe up lifted while the hand still moves: the three and two fingers left
  /// moving start nothing.
  @Test func fourFingersLiftedWhileMovingStartNoThreeFingerSwipe() {
    let updates = run([
      frame(0, fingers: 4, y: 0.3), frame(0.01, fingers: 4, y: 0.35),
      frame(0.02, fingers: 4, y: 0.4), frame(0.03, fingers: 3, y: 0.45),
      frame(0.04, fingers: 3, y: 0.5), frame(0.05, fingers: 3, y: 0.55),
      frame(0.06, fingers: 2, y: 0.6), frame(0.07, fingers: 0, y: 0),
    ])
    #expect(began(updates) == [SwipeGesture(fingers: 4, direction: .vertical)])
  }

  @Test func onceTheFingersAreUpThreeFingersSwipeAgain() {
    let updates = run([
      frame(0, fingers: 4, y: 0.3), frame(0.01, fingers: 4, y: 0.4),
      frame(0.02, fingers: 3, y: 0.45), frame(0.03, fingers: 0, y: 0),
      frame(0.1, fingers: 3, y: 0.3), frame(0.11, fingers: 3, y: 0.4),
    ])
    #expect(
      began(updates) == [
        SwipeGesture(fingers: 4, direction: .vertical),
        SwipeGesture(fingers: 3, direction: .vertical),
      ])
  }

  /// Three fingers moved before the fourth landed: their swipe ends where it is, and the
  /// four-finger one takes over.
  @Test func aFourthFingerLandingHandsTheSwipeOver() {
    let updates = run([
      frame(0, fingers: 3, y: 0.3), frame(0.01, fingers: 3, y: 0.35),
      frame(0.02, fingers: 3, y: 0.4), frame(0.03, fingers: 4, y: 0.4),
      frame(0.04, fingers: 4, y: 0.45), frame(0.05, fingers: 4, y: 0.5),
    ])
    #expect(
      began(updates) == [
        SwipeGesture(fingers: 3, direction: .vertical),
        SwipeGesture(fingers: 4, direction: .vertical),
      ])
    #expect(updates.contains(.ended(velocity: 0)))
  }
}
