import CoreGraphics

/// A display's wallpaper as it is, and blurred and dimmed for behind the cards.
struct Wallpaper {
  let picture: CGImage
  let background: CGImage?
}
