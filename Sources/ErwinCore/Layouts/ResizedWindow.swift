import CoreGraphics

package struct ResizedWindow: Equatable, Sendable {
  /// In the workspace's list.
  package let index: Int
  /// Where the user dragged the window's edges.
  package let frame: CGRect
  /// The view of a scrolling layout the frame was dragged in.
  package let view: ViewAnchor<Int>

  package init(index: Int, frame: CGRect, view: ViewAnchor<Int>) {
    self.index = index
    self.frame = frame
    self.view = view
  }
}
