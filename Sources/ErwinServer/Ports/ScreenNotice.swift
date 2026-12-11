import CoreGraphics

/// A brief notice of a short text in the middle of a display: the layout just chosen, the
/// workspace just shown. The real one is a window of erwind's that fades out by itself
/// (`ErwinPlatform.MacScreenNotice`); tests use a fake.
@MainActor
package protocol ScreenNotice: AnyObject {
  /// Shows `text` in the middle of `area`, in Accessibility coordinates, in place of any notice
  /// still showing.
  func show(_ text: String, in area: CGRect)
}
