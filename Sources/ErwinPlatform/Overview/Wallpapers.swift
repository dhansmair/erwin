import CoreImage
import ErwinCore

/// Each display's wallpaper, blurred for the overview's background and kept from one opening to
/// the next: blurring it is the slow part. How the picture is taken is the caller's: a
/// screenshot of the desktop with the Screen Recording permission.
@MainActor
final class Wallpapers {
  /// A wallpaper and what it was made for.
  private struct Kept {
    let frame: CGRect
    let blur: Double
    let taken: ContinuousClock.Instant
    let wallpaper: Wallpaper
  }

  /// A wallpaper is taken again after this, so a new one (or a dynamic one moving on) shows.
  private static let life = Duration.seconds(600)

  private let now: () -> ContinuousClock.Instant
  private let context = CIContext()
  private var kept: [UInt32: Kept] = [:]

  init(now: @escaping () -> ContinuousClock.Instant = { .now }) {
    self.now = now
  }

  /// The wallpaper of `display` blurred as `style` says: the kept one while it is for the
  /// display's frame and that blur and not too old, or else one `take`n now and kept; nil if
  /// none could be taken.
  func wallpaper(
    of display: DisplayInfo, style: OverviewStyle, taking take: () async -> CGImage?
  ) async -> (wallpaper: Wallpaper, isKept: Bool)? {
    if let kept = kept[display.id], kept.frame == display.frame, kept.blur == style.blur,
      now() - kept.taken < Self.life
    {
      return (kept.wallpaper, true)
    }
    guard let picture = await take() else { return nil }
    let wallpaper = Wallpaper(picture: picture, background: background(from: picture, style))
    kept[display.id] = Kept(
      frame: display.frame, blur: style.blur, taken: now(), wallpaper: wallpaper)
    return (wallpaper, false)
  }

  /// The wallpaper at half size, blurred as the style says.
  private func background(from wallpaper: CGImage, _ style: OverviewStyle) -> CGImage? {
    let half = CIImage(cgImage: wallpaper).transformed(by: CGAffineTransform(scaleX: 0.5, y: 0.5))
    let output = half.clampedToExtent().applyingGaussianBlur(sigma: style.blur)
      .cropped(to: half.extent)
    return context.createCGImage(output, from: half.extent)
  }
}
