import ErwinCore

/// Each window as it was when the overview opened (`overview.pictures = "still"`).
@MainActor
final class StillPictureMode: OverviewPictureMode {
  private let capture: any WindowCapturing

  init(capture: any WindowCapturing) {
    self.capture = capture
  }

  var fadesIn: Bool { false }
  var keepsWindowsBehindDrawing: Bool { false }

  func take(
    for scene: OverviewScene,
    late: @escaping @MainActor (WindowID, OverviewWindowContent) -> Void
  ) async -> OverviewOpening {
    let pictures = await capture.pictures(for: scene) { windowID, picture in
      late(windowID, .picture(picture))
    }
    return OverviewOpening(
      windows: pictures.windows.mapValues(OverviewWindowContent.picture),
      wallpapers: pictures.wallpapers)
  }

  func opened(
    _ scene: OverviewScene,
    changed: @escaping @MainActor (WindowID, OverviewWindowContent) -> Void
  ) {}

  func stop() {}
}
