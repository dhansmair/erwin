import ErwinCore

extension Config {
  /// How a workspace slide is shown.
  package struct Slides: Equatable, Sendable {
    static let scaleRange = 0.5...1.0

    package var mode: SlideMode
    /// The size the leaving workspace shrinks to as it slides out, and the arriving one grows
    /// from; 1 keeps their size. Only pictures can be scaled.
    package var scale: Double

    package init(mode: SlideMode = .windows, scale: Double = 0.9) {
      self.mode = mode
      self.scale = scale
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
      }, write: { .string($0.mode.rawValue) }),
    Setting(
      "scale",
      read: { slides, value, name throws(ConfigError) in
        slides.scale = try Section.number(value, name, in: scaleRange)
      }, write: { .float($0.scale) }),
  ]
}
