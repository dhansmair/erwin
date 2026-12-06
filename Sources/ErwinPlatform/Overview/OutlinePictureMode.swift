import CoreGraphics
import ErwinCore

/// Each window as an outline with its app's icon (`overview.pictures = "outlines"`, or no Screen
/// Recording permission): nothing is taken, so the wallpaper comes from its file. Its first frame
/// can't be the display as it is, so the overview fades in.
@MainActor
final class OutlinePictureMode: OverviewPictureMode {
  private let desktop: any DesktopReading
  /// Kept apart from the screenshots' own, so a screenshot kept isn't mixed with a file.
  private let wallpapers: Wallpapers

  init(desktop: any DesktopReading, wallpapers: Wallpapers = Wallpapers()) {
    self.desktop = desktop
    self.wallpapers = wallpapers
  }

  var keepsWindowsBehindDrawing: Bool { false }
  var fadesIn: Bool { true }

  func take(
    for scene: OverviewScene,
    late: @escaping @MainActor (WindowID, OverviewWindowContent) -> Void
  ) async -> OverviewOpening {
    var opening = OverviewOpening()
    var icons: [Int32: CGImage?] = [:]
    for window in scene.windows {
      let icon = window.processID.flatMap { processID in
        if let known = icons[processID] { return known }
        let icon = desktop.icon(ofProcess: processID)
        icons[processID] = icon
        return icon
      }
      opening.windows[window.id] = .outline(icon: icon)
    }
    for row in scene.rows {
      let display = row.display
      let taken = await wallpapers.wallpaper(of: display, style: scene.style) {
        await desktop.wallpaperFile(of: display)
      }
      opening.wallpapers[display.id] = taken?.wallpaper
    }
    return opening
  }

  func opened(
    _ scene: OverviewScene,
    changed: @escaping @MainActor (WindowID, OverviewWindowContent) -> Void
  ) {}

  func stop() {}
}
