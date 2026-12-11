import Darwin
import Foundation

package enum BootTime {
  /// When the Mac booted (`kern.boottime`), or `nil` if macOS doesn't say.
  package static func current() -> Date? {
    var time = timeval()
    var size = MemoryLayout<timeval>.size
    var name: [Int32] = [CTL_KERN, KERN_BOOTTIME]
    guard sysctl(&name, 2, &time, &size, nil, 0) == 0, time.tv_sec > 0 else { return nil }
    return Date(
      timeIntervalSince1970: TimeInterval(time.tv_sec) + TimeInterval(time.tv_usec) / 1_000_000)
  }
}
