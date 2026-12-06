import CoreGraphics
import ErwinCore

/// What `OutlinePictureMode` needs of macOS without the Screen Recording permission: a seam over
/// AppKit, so what it hands over can be tested.
@MainActor
protocol DesktopReading: AnyObject {
  /// The icon of the app running as `processID`.
  func icon(ofProcess processID: Int32) -> CGImage?
  /// The picture file the display's wallpaper is made from, loaded; nil if it isn't one (a
  /// dynamic or aerial wallpaper may not be).
  func wallpaperFile(of display: DisplayInfo) async -> CGImage?
}
