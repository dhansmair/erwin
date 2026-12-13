import CoreGraphics

package struct RestingView: Equatable, Sendable {
  package let view: ViewAnchor<Int>
  /// How far this view is scrolled from the first one, in points.
  package let offset: CGFloat
  /// Whether the workspace's view rests here now.
  package let isCurrent: Bool
}
