import CoreGraphics
import ErwinCore

/// What the overview's panels open with: what each window shows, and each display's wallpaper.
struct OverviewOpening {
  /// A window missing here is waiting.
  var windows: [WindowID: OverviewWindowContent] = [:]
  /// By display id.
  var wallpapers: [UInt32: CGImage] = [:]
  /// The wallpaper blurred and dimmed for behind the cards, by display id.
  var backgrounds: [UInt32: CGImage] = [:]

  func content(of windowID: WindowID) -> OverviewWindowContent {
    windows[windowID] ?? .waiting
  }
}
