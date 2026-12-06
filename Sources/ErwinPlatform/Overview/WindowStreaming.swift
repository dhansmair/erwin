import CoreVideo
import ErwinCore

/// What `OverviewPictureSource` needs of `WindowStreams`: a seam over ScreenCaptureKit's
/// streams, so when they start and stop can be tested.
@MainActor
protocol WindowStreaming: AnyObject {
  /// Streams every window of `scene`, handing each new frame to `deliver`, until `stop`.
  func start(
    for scene: OverviewScene, deliver: @escaping @MainActor (WindowID, IOSurfaceRef) -> Void)
  func stop()
}
