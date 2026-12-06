import ErwinCore

/// What `WindowCapture` took for the overview to open with.
struct CapturedPictures {
  var windows: [WindowID: WindowPicture] = [:]
  /// By display id.
  var wallpapers: [UInt32: Wallpaper] = [:]
}
