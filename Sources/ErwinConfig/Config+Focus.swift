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
        focus.tabs = try choice(value, name)
      }, write: { .string($0.tabs.rawValue) }),
    Setting(
      "floating",
      read: { focus, value, name throws(ConfigError) in
        focus.floating = try choice(value, name)
      }, write: { .string($0.floating.rawValue) }),
  ]

  private static func choice<Choice: RawRepresentable & CaseIterable>(
    _ value: TOMLValue, _ name: String
  ) throws(ConfigError) -> Choice where Choice.RawValue == String {
    guard case .string(let text) = value, let choice = Choice(rawValue: text) else {
      let names = Choice.allCases.map { "\"\($0.rawValue)\"" }.joined(separator: ", ")
      throw .invalid("\(name) must be one of \(names)")
    }
    return choice
  }
}
