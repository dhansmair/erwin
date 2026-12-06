import CoreGraphics
import ErwinCore

/// What `WindowCapture` took for the overview to open with.
struct CapturedPictures {
  var windows: [WindowID: WindowPicture] = [:]
  /// By display id.
  var wallpapers: [UInt32: CGImage] = [:]
  /// The wallpaper blurred and dimmed for behind the cards, by display id.
  var backgrounds: [UInt32: CGImage] = [:]
}
