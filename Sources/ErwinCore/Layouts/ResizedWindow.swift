import CoreGraphics

package struct ResizedWindow: Equatable, Sendable {
  /// In the workspace's list.
  package let index: Int
  /// Where the user dragged the window's edges.
  package let frame: CGRect
  /// The index of the window at the left edge of a scrolling layout's view, which the frame was
  /// dragged in.
  package let view: Int

  package init(index: Int, frame: CGRect, view: Int) {
    self.index = index
    self.frame = frame
    self.view = view
  }
}
