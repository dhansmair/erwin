import ErwinCore

/// What `OverviewPictureSource` needs of `WindowCapture`: a seam over ScreenCaptureKit, so the
/// order pictures come in can be tested.
@MainActor
protocol WindowCapturing: AnyObject {
  /// Whether erwind has the Screen Recording permission.
  var isPermitted: Bool { get }
  func askForPermission()
  /// The current workspaces' windows and the wallpapers; the other windows go to `late` as each
  /// comes in, before or after this returns.
  func pictures(
    for scene: OverviewScene, late: @escaping @MainActor (WindowID, WindowPicture) -> Void
  ) async -> CapturedPictures
}
