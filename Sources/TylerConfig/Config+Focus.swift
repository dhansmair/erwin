extension Config {
  /// What `window focus` goes through.
  package struct Focus: Equatable, Sendable {
    package var tabs: FocusTabs

    package init(tabs: FocusTabs = .skip) {
      self.tabs = tabs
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
        guard case .string(let text) = value, let tabs = FocusTabs(rawValue: text) else {
          let names = FocusTabs.allCases.map { "\"\($0.rawValue)\"" }.joined(separator: " or ")
          throw .invalid("\(name) must be \(names)")
        }
        focus.tabs = tabs
      }, write: { .string($0.tabs.rawValue) })
  ]
}
