import CoreGraphics

/// Places no window: each stays where the user puts it, and the workspace treats it as floating
/// (see `Workspace.isFloating`), so it parks and comes back with its workspace.
package struct FloatLayout: Layout {
  package static var placesWindows: Bool { false }

  package init() {}

  package func frames(
    of windows: [TiledWindow], state: FloatLayoutState, in area: CGRect, gaps: LayoutGaps
  ) -> [CGRect] {
    []
  }
}
