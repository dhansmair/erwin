import Foundation

/// `docs/erwin.toml`, built into the binary: every setting at its default, with what it does.
package enum SampleConfig {
  package static let contents = Data(PackageResources.erwin_toml)

  /// Never replaces a file that is there, even one written meanwhile. Returns whether it wrote.
  package static func writeIfMissing(at path: String) throws -> Bool {
    let files = FileManager.default
    guard !files.fileExists(atPath: path) else { return false }
    let directory = (path as NSString).deletingLastPathComponent
    try files.createDirectory(atPath: directory, withIntermediateDirectories: true)
    do {
      try contents.write(to: URL(fileURLWithPath: path), options: .withoutOverwriting)
    } catch CocoaError.fileWriteFileExists {
      return false
    }
    return true
  }
}
