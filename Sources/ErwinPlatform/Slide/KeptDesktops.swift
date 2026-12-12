import CoreGraphics
import ErwinCore

/// Each display's desktop (its wallpaper and icons), the background of a picture slide, kept from
/// one slide to the next so taking it doesn't hold up every switch. How it is taken is the
/// caller's.
@MainActor
final class KeptDesktops {
  private struct Kept {
    let frame: CGRect
    let taken: ContinuousClock.Instant
    let picture: CGImage
  }

  /// A desktop is taken again after this, so a new wallpaper, or a dynamic one moving on, shows.
  static let life = Duration.seconds(600)

  private let now: () -> ContinuousClock.Instant
  private var kept: [UInt32: Kept] = [:]

  init(now: @escaping () -> ContinuousClock.Instant = { .now }) {
    self.now = now
  }

  /// The desktop of `display`: the kept one while it is for the display's frame and not too old,
  /// or else one `take`n now and kept; nil if none could be taken.
  func desktop(
    of display: DisplayInfo, taking take: () async -> CGImage?
  ) async -> (picture: CGImage, isKept: Bool)? {
    if let kept = kept[display.id], kept.frame == display.frame, now() - kept.taken < Self.life {
      return (kept.picture, true)
    }
    guard let picture = await take() else { return nil }
    kept[display.id] = Kept(frame: display.frame, taken: now(), picture: picture)
    return (picture, false)
  }
}
