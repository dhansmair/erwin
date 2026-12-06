import CoreVideo
import ErwinCore

@testable import ErwinPlatform

/// Streams that send frames when a test says.
@MainActor
final class FakeWindowStreaming: WindowStreaming {
  private(set) var starts = 0
  private(set) var stops = 0
  private var deliver: (@MainActor (WindowID, IOSurfaceRef) -> Void)?

  var isStreaming: Bool { deliver != nil }

  func start(
    for scene: OverviewScene, deliver: @escaping @MainActor (WindowID, IOSurfaceRef) -> Void
  ) {
    starts += 1
    self.deliver = deliver
  }

  func stop() {
    stops += 1
    deliver = nil
  }

  /// A frame for `windowID`, through `delivery` if given: what the streams started then deliver
  /// to, for a frame already on its way when they stopped.
  func send(
    _ frame: IOSurfaceRef, of windowID: WindowID,
    through delivery: (@MainActor (WindowID, IOSurfaceRef) -> Void)? = nil
  ) {
    (delivery ?? deliver)?(windowID, frame)
  }

  var delivery: (@MainActor (WindowID, IOSurfaceRef) -> Void)? { deliver }
}
