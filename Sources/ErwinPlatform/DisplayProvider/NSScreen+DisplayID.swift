import AppKit

extension NSScreen {
  /// The display's `CGDirectDisplayID`, which `DisplayInfo.id` is.
  var displayID: UInt32? {
    (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
  }
}
