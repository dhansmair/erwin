/// A recognizer for each bound finger count, fed the same frames. Fingers land and lift one at a
/// time, so a swipe with more fingers begins and ends with frames of fewer: once a swipe began,
/// the recognizers with fewer fingers sit out until fewer fingers than any of them are down, or a
/// four-finger swipe lifted while moving would start a three-finger one.
package struct SwipeRecognizers: Equatable, Sendable {
  package let fingers: Set<Int>
  private var recognizers: [SwipeRecognizer]
  /// The finger count of the latest swipe that began, until the fingers are nearly all up.
  private var swipedWith: Int?

  package init(fingers: Set<Int>) {
    self.fingers = fingers
    recognizers = fingers.sorted().map { SwipeRecognizer(fingers: $0) }
  }

  package mutating func feed(_ frame: TouchFrame) -> [SwipeUpdate] {
    if frame.positions.count < (fingers.min() ?? 0) { swipedWith = nil }
    var updates: [SwipeUpdate] = []
    for index in recognizers.indices {
      let sitsOut = swipedWith.map { recognizers[index].fingers < $0 } ?? false
      let fed = sitsOut ? TouchFrame(time: frame.time, positions: []) : frame
      for update in recognizers[index].feed(fed) {
        if case .began = update {
          swipedWith = max(swipedWith ?? 0, recognizers[index].fingers)
        }
        updates.append(update)
      }
    }
    return updates
  }
}
