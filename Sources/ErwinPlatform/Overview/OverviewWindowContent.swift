import CoreGraphics
import CoreVideo

/// What a window in the overview shows.
enum OverviewWindowContent {
  /// Nothing yet: its picture is still being taken.
  case waiting
  case picture(WindowPicture)
  /// The latest frame of its stream, without its shadow: newer than any picture.
  case frame(IOSurfaceRef)
  /// An outline at its frame with its app's icon, if the app has one: no picture is taken.
  case outline(icon: CGImage?)
}
