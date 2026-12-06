import CoreMedia
import ErwinCore
import ErwinRuntime
import ScreenCaptureKit

/// Live pictures of the overview's windows while it is shown: a ScreenCaptureKit stream per window,
/// so a video or a terminal's output keeps moving in its card. Parked windows stream and keep
/// drawing; the windows behind the overview do too, since its panel isn't entirely opaque
/// (`devdocs/macos-behaviour.md`, Streaming windows).
@MainActor
final class WindowStreams: WindowStreaming {
  /// Frames are delivered on the main queue, where the overview's layers are, so each is shown
  /// as it comes without another hop.
  private final class Output: NSObject, SCStreamOutput, SCStreamDelegate, Sendable {
    let id: WindowID
    let deliver: @MainActor (WindowID, IOSurfaceRef) -> Void
    /// The frame shown, kept until the next replaces it: released, its surface would go back to
    /// the stream's pool and be drawn into while the card still shows it. Only touched on the
    /// main queue, where the stream delivers.
    nonisolated(unsafe) private var shown: CMSampleBuffer?

    init(id: WindowID, deliver: @escaping @MainActor (WindowID, IOSurfaceRef) -> Void) {
      self.id = id
      self.deliver = deliver
    }

    nonisolated func stream(
      _ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer, of type: SCStreamOutputType
    ) {
      guard type == .screen, Self.isComplete(buffer),
        let pixels = CMSampleBufferGetImageBuffer(buffer),
        let found = CVPixelBufferGetIOSurface(pixels)?.takeUnretainedValue()
      else { return }
      // Safe: the stream calls this on the main queue, so the surface stays on the main thread.
      nonisolated(unsafe) let surface = found
      shown = buffer
      MainActor.assumeIsolated { deliver(id, surface) }
    }

    nonisolated func stream(_ stream: SCStream, didStopWithError error: any Error) {
      WindowStreams.log.debug(
        "overview stream stopped - #\(id.rawValue) - \(error.localizedDescription)")
    }

    /// An idle frame, sent when nothing changed, has no picture.
    private nonisolated static func isComplete(_ buffer: CMSampleBuffer) -> Bool {
      guard
        let attachments = CMSampleBufferGetSampleAttachmentsArray(buffer, createIfNecessary: false)
          as? [[SCStreamFrameInfo: Any]],
        let status = attachments.first?[.status] as? Int
      else { return false }
      return status == SCFrameStatus.complete.rawValue
    }
  }

  private static let framesPerSecond: Int32 = 15
  /// Pixels per point: half a Retina display's, sharp at a card's size and soft only near the
  /// ends of the zoom, where the windows are nearly their own size.
  private static let pixelsPerPoint: CGFloat = 1
  private nonisolated static let log = ErwinLog(category: "indicator")

  private var streams: [(SCStream, Output)] = []
  private var starting: Task<Void, Never>?
  /// Stopping the streams of the last overview, which goes on after it closed.
  private var stopping: Task<Void, Never>?

  func start(
    for scene: OverviewScene, deliver: @escaping @MainActor (WindowID, IOSurfaceRef) -> Void
  ) {
    stop()
    starting = Task {
      let content: SCShareableContent
      do {
        content = try await SCShareableContent.excludingDesktopWindows(
          true, onScreenWindowsOnly: false)
      } catch {
        Self.log.warning("overview streams skipped - \(error.localizedDescription)")
        return
      }
      let shareable = Dictionary(
        content.windows.map { ($0.windowID, $0) }, uniquingKeysWith: { first, _ in first })
      let began = ContinuousClock.now
      for window in scene.windows {
        guard !Task.isCancelled else { return }
        guard let found = shareable[window.id.rawValue] else { continue }
        await begin(found, size: window.frame.size, id: window.id, deliver: deliver)
      }
      Self.log.debug(
        "overview streams started - \(streams.count) windows, in \(ContinuousClock.now - began)")
    }
  }

  func stop() {
    starting?.cancel()
    starting = nil
    let stopping = streams.map(\.0)
    streams = []
    guard !stopping.isEmpty else { return }
    self.stopping = Task {
      for stream in stopping { await Self.stop(stream) }
    }
  }

  private static func stop(_ stream: SCStream) async {
    do {
      try await stream.stopCapture()
    } catch {
      log.debug("overview stream stopping failed - \(error.localizedDescription)")
    }
  }

  private func begin(
    _ window: SCWindow, size: CGSize, id: WindowID,
    deliver: @escaping @MainActor (WindowID, IOSurfaceRef) -> Void
  ) async {
    let configuration = SCStreamConfiguration()
    configuration.width = max(1, Int(size.width * Self.pixelsPerPoint))
    configuration.height = max(1, Int(size.height * Self.pixelsPerPoint))
    // erwind's size, not ScreenCaptureKit's: its frame can be out of date.
    configuration.sourceRect = CGRect(origin: .zero, size: size)
    configuration.minimumFrameInterval = CMTime(value: 1, timescale: Self.framesPerSecond)
    configuration.showsCursor = false
    configuration.ignoreShadowsSingleWindow = true
    configuration.queueDepth = 4
    let output = Output(id: id, deliver: deliver)
    let stream = SCStream(
      filter: SCContentFilter(desktopIndependentWindow: window), configuration: configuration,
      delegate: output)
    do {
      try stream.addStreamOutput(output, type: .screen, sampleHandlerQueue: .main)
      try await stream.startCapture()
    } catch {
      Self.log.debug("overview stream failed - #\(id.rawValue) - \(error.localizedDescription)")
      return
    }
    guard !Task.isCancelled else {
      await Self.stop(stream)
      return
    }
    streams.append((stream, output))
  }
}
