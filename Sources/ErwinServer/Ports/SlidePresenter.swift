import ErwinCore

/// Shows a workspace slide with pictures over a panel on its display, while the real windows
/// jump to where they end up under it. The real one takes the pictures with ScreenCaptureKit
/// (`ErwinPlatform.MacSlidePresenter`); tests use a fake. It never moves a window: the manager
/// places them between `cover` and `slide`.
@MainActor
package protocol SlidePresenter: AnyObject {
  /// Whether it may take pictures of the windows (the Screen Recording permission), as it was when
  /// erwind started: macOS tells a process of a grant only once it restarts.
  var canTakePictures: Bool { get }
  /// Asks macOS for the permission, the first time it is called; returns whether it asked.
  func askForScreenRecording() -> Bool
  /// Takes pictures of the leaving windows and covers the display with them, for a slide that
  /// takes `duration`; false if it couldn't, with nothing shown. A `lift` before it is done
  /// leaves nothing shown either.
  func cover(_ slide: PictureSlide, lasting duration: Duration) async -> Bool
  /// Takes pictures of the entering windows, in their slots under the panel now, and slides both
  /// groups; returns once the slide has run. The panel stays up until `lift`.
  func slide() async
  /// Takes the panel away at once, whatever it is doing.
  func lift()
}
