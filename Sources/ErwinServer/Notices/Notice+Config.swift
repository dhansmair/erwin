import Foundation

extension Notice {
  /// The config file couldn't be read; `consequence` says which settings are used instead.
  package static func configBroken(path: String, error: String, consequence: String) -> Notice {
    let file = (path as NSString).abbreviatingWithTildeInPath
    return Notice(
      key: "config", title: "Config not loaded", body: "\(file): \(error). \(consequence)",
      opening: .config)
  }
}
