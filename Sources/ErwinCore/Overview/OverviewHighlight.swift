import CoreGraphics

/// The border around the current workspace's card: where it is and how much of it shows, 0 to 1.
/// It fades where it goes from one line of cards to another.
package struct OverviewHighlight: Equatable, Sendable {
  package let frame: CGRect
  package let opacity: Double

  package init(frame: CGRect, opacity: Double = 1) {
    self.frame = frame
    self.opacity = opacity
  }
}
