import ErwinCore

extension Config {
  /// How a workspace slide is shown.
  package struct Slides: Equatable, Sendable {
    package var mode: SlideMode

    package init(mode: SlideMode = .windows) {
      self.mode = mode
    }
  }
}

extension Config.Slides {
  init(_ value: TOMLValue) throws(ConfigError) {
    self = try Section.read("slides", value, into: Self(), Self.settings)
  }

  /// The keys of `[slides]`, and how each is read.
  static let settings: [Setting<Self>] = [
    Setting(
      "mode",
      read: { slides, value, name throws(ConfigError) in
        slides.mode = try Section.choice(value, name)
      }, write: { .string($0.mode.rawValue) })
  ]
}
