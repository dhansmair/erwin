import CoreGraphics
import ErwinCore

@testable import ErwinPlatform

/// Icons and wallpaper files a test gives, counting what was asked for.
@MainActor
final class FakeDesktopReading: DesktopReading {
  var icons: [Int32: CGImage] = [:]
  /// By display id.
  var wallpaperFiles: [UInt32: CGImage] = [:]
  private(set) var iconAsks: [Int32] = []

  func icon(ofProcess processID: Int32) -> CGImage? {
    iconAsks.append(processID)
    return icons[processID]
  }

  func wallpaperFile(of display: DisplayInfo) async -> CGImage? {
    wallpaperFiles[display.id]
  }
}
