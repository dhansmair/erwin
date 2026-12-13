import CoreGraphics

/// A sideways swipe in the overview on the vertical axis, over the card with the border on it
/// whose workspace has a view: the view follows the fingers, as the same swipe moves it outside
/// the overview, and on release settles on the view `Snap` picks. Only the card's windows move,
/// under the border, which stays on the view.
package struct OverviewViewSwipe: Equatable, Sendable {
  package let display: DisplayKey
  /// The workspace whose card it scrolls.
  package let number: Int
  private let scroll: ViewScroll
  /// Where the view is, in points from the first one (`Workspace.View.offset`).
  package private(set) var offset: CGFloat

  /// Where the view was when the swipe began.
  package var startOffset: CGFloat { scroll.offsets[scroll.startIndex] }

  package init(display: DisplayKey, number: Int, scroll: ViewScroll) {
    self.display = display
    self.number = number
    self.scroll = scroll
    offset = scroll.offsets[scroll.startIndex]
  }

  /// The fingers have gone `travel` trackpad widths to the right since the swipe began;
  /// `distance` of travel moves the view a display's width.
  package mutating func move(travel: Double, distance: Double) {
    guard distance > 0 else { return }
    offset = scroll.position(movedBy: travel / distance)
  }

  /// The view it settles on, the fingers lifting at `velocity` trackpad widths a second: the one
  /// it began at (`isCurrent`) if they didn't go far or fast enough.
  package func end(velocity: Double, distance: Double) -> Workspace.View {
    guard distance > 0 else { return scroll.views[scroll.startIndex] }
    let width = Double(scroll.viewWidth)
    let target = Snap.target(
      offset: offset, velocity: CGFloat(-velocity / distance * width), points: scroll.offsets,
      flickVelocity: CGFloat(SwipeSession.flickVelocity * width))
    let index = scroll.offsets.firstIndex(of: target) ?? scroll.startIndex
    return scroll.views[index]
  }
}
