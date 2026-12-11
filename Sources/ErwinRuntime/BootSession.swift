import Darwin
import Foundation

package enum BootSession {
  /// The ID macOS gives this boot (`kern.bootsessionuuid`), or `nil` if it doesn't say. Unlike
  /// the boot time, which macOS derives from the clock, it doesn't move when the clock is set.
  package static func current() -> String? {
    var size = 0
    guard sysctlbyname("kern.bootsessionuuid", nil, &size, nil, 0) == 0, size > 1 else {
      return nil
    }
    var bytes = [CChar](repeating: 0, count: size)
    guard sysctlbyname("kern.bootsessionuuid", &bytes, &size, nil, 0) == 0 else { return nil }
    return String(bytes: bytes.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), encoding: .utf8)
  }
}
