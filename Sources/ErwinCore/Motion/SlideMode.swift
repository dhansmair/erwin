/// How a workspace slide is shown (`slides.mode`): pictures of the windows slide over a panel
/// while the windows jump to where they end up under it, or the windows themselves slide.
package enum SlideMode: String, CaseIterable, Sendable {
  case pictures
  case windows

  package var wantsPermission: Bool { self == .pictures }

  /// What can be shown: without the Screen Recording permission, the windows slide.
  package func resolved(canTakePictures: Bool) -> Self {
    canTakePictures ? self : .windows
  }
}
