extension Config {
  package struct Focus: Equatable, Sendable {
    package var tabs: FocusTabs
    package var floating: FocusFloating

    package init(tabs: FocusTabs = .skip, floating: FocusFloating = .within) {
      self.tabs = tabs
      self.floating = floating
    }
  }
}

extension Config.Focus {
  init(_ value: TOMLValue) throws(ConfigError) {
    self = try Section.read("focus", value, into: Self(), Self.settings)
  }

  /// The keys of `[focus]`, and how each is read.
  static let settings: [Setting<Self>] = [
    Setting(
      "tabs",
      read: { focus, value, name throws(ConfigError) in
        focus.tabs = try Section.choice(value, name)
      }, write: { .string($0.tabs.rawValue) }),
    Setting(
      "floating",
      read: { focus, value, name throws(ConfigError) in
        focus.floating = try Section.choice(value, name)
      }, write: { .string($0.floating.rawValue) }),
  ]
}
