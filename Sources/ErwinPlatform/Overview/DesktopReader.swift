import AppKit
import ErwinCore
import ErwinRuntime

/// The apps' icons and the wallpapers' files, which macOS gives without the Screen Recording
/// permission.
@MainActor
final class DesktopReader: DesktopReading {
  private static let log = ErwinLog(category: "indicator")
  /// The size an icon is drawn at, in pixels: enough for the largest card on a Retina display.
  private static let iconSize = CGSize(width: 256, height: 256)

  func icon(ofProcess processID: Int32) -> CGImage? {
    guard let icon = NSRunningApplication(processIdentifier: processID)?.icon else {
      Self.log.debug("app icon skipped - pid \(processID) - no running app")
      return nil
    }
    var rect = CGRect(origin: .zero, size: Self.iconSize)
    return icon.cgImage(forProposedRect: &rect, context: nil, hints: nil)
  }

  func wallpaperFile(of display: DisplayInfo) async -> CGImage? {
    guard let screen = NSScreen.screens.first(where: { Self.id(of: $0) == display.id }),
      let url = NSWorkspace.shared.desktopImageURL(for: screen)
    else {
      Self.log.info("wallpaper skipped - display \(display.id) - no picture file")
      return nil
    }
    let loaded = await Self.load(url)
    if loaded == nil {
      Self.log.info("wallpaper skipped - display \(display.id) - not a picture file")
    }
    return loaded
  }

  private static func id(of screen: NSScreen) -> UInt32? {
    (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
  }

  /// The first picture in the file, read off the main actor; a dynamic wallpaper holds several.
  private nonisolated static func load(_ url: URL) async -> CGImage? {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(source, 0, nil)
  }
}
