import CoreGraphics
import ErwinCore

/// Each window as an outline with its app's icon (`overview.pictures = "outlines"`, or no Screen
/// Recording permission): nothing is taken, so the wallpaper comes from its file. Its first frame
/// can't be the display as it is, so the overview fades in. The still pictures fall back on it
/// for what they couldn't take.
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

  func take(
    for scene: OverviewScene,
    late: @escaping @MainActor (WindowID, OverviewWindowContent) -> Void
  ) async -> OverviewOpening {
    var opening = OverviewOpening(
      windows: outlines(of: scene.windows),
      wallpapers: await wallpapers(of: scene.rows.map(\.display), style: scene.style))
    opening.fadesIn = true
    return opening
  }

  func outline(of window: OverviewScene.Window) -> OverviewWindowContent {
    .outline(icon: window.processID.flatMap(desktop.icon(ofProcess:)))
  }

  /// Each window's outline, its app's icon asked for once.
  func outlines(of windows: [OverviewScene.Window]) -> [WindowID: OverviewWindowContent] {
    var icons: [Int32: CGImage?] = [:]
    var outlines: [WindowID: OverviewWindowContent] = [:]
    for window in windows {
      let icon = window.processID.flatMap { processID in
        if let known = icons[processID] { return known }
        let icon = desktop.icon(ofProcess: processID)
        icons[processID] = icon
        return icon
      }
      outlines[window.id] = .outline(icon: icon)
    }
    return outlines
  }

  /// Each display's wallpaper from its file, by display id; one without a file is left out.
  func wallpapers(of displays: [DisplayInfo], style: OverviewStyle) async -> [UInt32: Wallpaper] {
    var taken: [UInt32: Wallpaper] = [:]
    for display in displays {
      let wallpaper = await wallpapers.wallpaper(of: display, style: style) {
        await desktop.wallpaperFile(of: display)
      }
      taken[display.id] = wallpaper?.wallpaper
    }
    return taken
  }

  func opened(
    _ scene: OverviewScene,
    changed: @escaping @MainActor (WindowID, OverviewWindowContent) -> Void
  ) {}

  func stop() {}
}
