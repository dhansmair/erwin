import Foundation

extension Notice {
  static let configKey = "config"

  /// The config file couldn't be read; `consequence` says which settings are used instead.
  package static func configBroken(path: String, error: String, consequence: String) -> Notice {
    let file = (path as NSString).abbreviatingWithTildeInPath
    let reason = error.hasSuffix(".") ? String(error.dropLast()) : error
    return Notice(
      key: configKey, title: "Config not loaded", body: "\(file): \(reason). \(consequence)",
      opening: .config)
  }
}
