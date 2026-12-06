import ErwinCore
import ErwinRuntime

/// Each window as it was when the overview opened (`overview.pictures = "still"`). A window or
/// wallpaper whose picture can't be taken is shown as the outlines show it: the permission taken
/// away under a running erwind leaves every picture empty (`devdocs/macos-behaviour.md`). With a
/// current workspace's window an outline, or a wallpaper from its file, the first frame isn't the
/// display as it is, so the overview fades in.
@MainActor
final class StillPictureMode: OverviewPictureMode {
  private static let log = ErwinLog(category: "indicator")

  private let capture: any WindowCapturing
  private let outlines: OutlinePictureMode

  init(capture: any WindowCapturing, outlines: OutlinePictureMode) {
    self.capture = capture
    self.outlines = outlines
  }

  var keepsWindowsBehindDrawing: Bool { false }

  func take(
    for scene: OverviewScene,
    late: @escaping @MainActor (WindowID, OverviewWindowContent) -> Void
  ) async -> OverviewOpening {
    let windows = Dictionary(
      scene.windows.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    let pictures = await capture.pictures(for: scene) { [outlines] windowID, picture in
      if let picture {
        late(windowID, .picture(picture))
      } else if let window = windows[windowID] {
        late(windowID, outlines.outline(of: window))
      } else {
        Self.log.debug("overview outline skipped - #\(windowID.rawValue) - not in the scene")
      }
    }
    let current = scene.rows.flatMap(\.cards).filter(\.isCurrent).flatMap(\.windows)
    let missing = current.filter { pictures.windows[$0.id] == nil }
    let displays = scene.rows.map(\.display).filter { pictures.wallpapers[$0.id] == nil }
    if !missing.isEmpty || !displays.isEmpty {
      Self.log.info(
        "overview pictures failed - \(missing.count) of \(current.count) current windows, "
          + "\(displays.count) wallpapers - shown as outlines")
    }
    var opening = OverviewOpening(
      windows: pictures.windows.mapValues(OverviewWindowContent.picture),
      wallpapers: pictures.wallpapers)
    opening.windows.merge(outlines.outlines(of: missing)) { picture, _ in picture }
    opening.wallpapers.merge(await outlines.wallpapers(of: displays, style: scene.style)) {
      taken, _ in taken
    }
    opening.fadesIn = !missing.isEmpty || !displays.isEmpty
    return opening
  }

  func opened(
    _ scene: OverviewScene,
    changed: @escaping @MainActor (WindowID, OverviewWindowContent) -> Void
  ) {}

  func stop() {}
}
