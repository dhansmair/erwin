import ErwinCore

/// Each window as it is, moving while the overview is shown (`overview.pictures = "live"`): it
/// opens with still pictures, since its first frame must be the display as it is, and streams
/// every window once it is open. The windows behind it must keep drawing for their streams
/// (`devdocs/macos-behaviour.md`, Streaming windows).
@MainActor
final class LivePictureMode: OverviewPictureMode {
  private let still: StillPictureMode
  private let streams: any WindowStreaming

  init(still: StillPictureMode, streams: any WindowStreaming) {
    self.still = still
    self.streams = streams
  }

  var fadesIn: Bool { false }
  var keepsWindowsBehindDrawing: Bool { true }

  func take(
    for scene: OverviewScene,
    late: @escaping @MainActor (WindowID, OverviewWindowContent) -> Void
  ) async -> OverviewOpening {
    await still.take(for: scene, late: late)
  }

  func opened(
    _ scene: OverviewScene,
    changed: @escaping @MainActor (WindowID, OverviewWindowContent) -> Void
  ) {
    streams.start(for: scene) { windowID, frame in changed(windowID, .frame(frame)) }
  }

  func stop() {
    streams.stop()
  }
}
