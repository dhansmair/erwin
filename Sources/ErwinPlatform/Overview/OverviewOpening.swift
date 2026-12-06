import ErwinCore

/// What the overview's panels open with: what each window shows, and each display's wallpaper.
struct OverviewOpening {
  /// A window missing here is waiting.
  var windows: [WindowID: OverviewWindowContent] = [:]
  /// By display id.
  var wallpapers: [UInt32: Wallpaper] = [:]
  /// For the pictures' mode: the panels are then a hair short of opaque.
  var keepsWindowsBehindDrawing = false
  /// For the pictures' mode: its first frame isn't the display as it is, so it fades in and out.
  var fadesIn = false

  func content(of windowID: WindowID) -> OverviewWindowContent {
    windows[windowID] ?? .waiting
  }
}
