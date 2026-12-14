import CoreServices
import ErwinRuntime
import ErwinServer
import Foundation

/// Watches the folder the config file is in, not the file: most editors save by writing a new
/// file and renaming it over the old one, which a watch on the old file doesn't see. A config
/// that is a symlink is watched where it points too, since that is the file an editor writes.
@MainActor
package final class MacConfigFileWatch: ConfigFileWatch {
  private static let log = ErwinLog(category: "manager")
  /// How long FSEvents gathers events before handing them over; `ConfigWatching` waits for the
  /// save to end anyway.
  private static let latency: CFTimeInterval = 0.05

  private var stream: FSEventStreamRef?
  private var files: Set<String> = []
  private var folders: Set<String> = []
  private var onChange: (@MainActor () -> Void)?

  package init() {}

  package func start(path: String, onChange: @escaping @MainActor () -> Void) {
    files = Self.realPaths(of: path)
    self.onChange = onChange
    folders = Set(files.map { ($0 as NSString).deletingLastPathComponent })
    // The manager holds the watch until erwind exits, so the stream can point at it unretained.
    var context = FSEventStreamContext(
      version: 0, info: Unmanaged.passUnretained(self).toOpaque(), retain: nil, release: nil,
      copyDescription: nil)
    let flags = FSEventStreamCreateFlags(
      kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagUseCFTypes)
    guard
      let stream = FSEventStreamCreate(
        nil, Self.callback, &context, Array(folders) as CFArray,
        FSEventStreamEventId(kFSEventStreamEventIdSinceNow), Self.latency, flags)
    else {
      Self.log.warning("config watching failed - \(path) - no event stream")
      return
    }
    FSEventStreamSetDispatchQueue(stream, .main)
    guard FSEventStreamStart(stream) else {
      FSEventStreamInvalidate(stream)
      FSEventStreamRelease(stream)
      Self.log.warning("config watching failed - \(path) - the event stream didn't start")
      return
    }
    self.stream = stream
    Self.log.info("config watching started - \(path)")
  }

  /// Events dropped under load, or a folder moved or replaced, come as one event on a folder
  /// rather than one per file; the config may have changed then too, and a reload of an
  /// unchanged file is skipped anyway.
  private static let folderWideFlags = FSEventStreamEventFlags(
    kFSEventStreamEventFlagMustScanSubDirs | kFSEventStreamEventFlagRootChanged)

  private func changed(_ paths: [String], flags: [FSEventStreamEventFlags]) {
    let concernsConfig =
      paths.contains { files.contains($0) || folders.contains($0) }
      || flags.contains { $0 & Self.folderWideFlags != 0 }
    guard concernsConfig else { return }
    onChange?()
  }

  private static let callback: FSEventStreamCallback = { _, info, count, eventPaths, flags, _ in
    guard let info else { return }
    let watch = Unmanaged<MacConfigFileWatch>.fromOpaque(info).takeUnretainedValue()
    let paths = unsafeBitCast(eventPaths, to: NSArray.self) as? [String] ?? []
    let eventFlags = Array(UnsafeBufferPointer(start: flags, count: count))
    // The stream's queue is `.main`.
    MainActor.assumeIsolated { watch.changed(paths, flags: eventFlags) }
  }

  /// The paths FSEvents names the config by: its folder with symlinks resolved, and the file a
  /// symlinked config points to.
  private static func realPaths(of path: String) -> Set<String> {
    let name = (path as NSString).lastPathComponent
    let folder = (path as NSString).deletingLastPathComponent
    var paths: Set<String> = [
      ((realPath(folder) ?? folder) as NSString).appendingPathComponent(name)
    ]
    if let target = realPath(path) { paths.insert(target) }
    return paths
  }

  private static func realPath(_ path: String) -> String? {
    guard let resolved = realpath(path, nil) else { return nil }
    defer { free(resolved) }
    return String(cString: resolved)
  }
}
