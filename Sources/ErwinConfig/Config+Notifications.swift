extension Config {
  /// The macOS notifications erwin posts when something fails that the user would otherwise not
  /// see: a config that can't be read, a command run from a hotkey, a permission taken away.
  package struct Notifications: Equatable, Sendable {
    package var enabled: Bool

    package init(enabled: Bool = true) {
      self.enabled = enabled
    }
  }
}

extension Config.Notifications {
  init(_ value: TOMLValue) throws(ConfigError) {
    self = try Section.read("notifications", value, into: Self(), Self.settings)
  }

  /// The keys of `[notifications]`, and how each is read.
  static let settings: [Setting<Self>] = [
    Setting(
      "enabled",
      read: { notifications, value, name throws(ConfigError) in
        notifications.enabled = try Section.boolean(value, name)
      }, write: { .boolean($0.enabled) })
  ]
}
