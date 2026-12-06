import CoreGraphics

/// A display's wallpaper as it is, and blurred for behind the cards.
struct Wallpaper {
  let sharpPicture: CGImage
  let blurredPicture: CGImage?
}
