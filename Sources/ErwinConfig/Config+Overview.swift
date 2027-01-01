import ErwinCore

extension Config {
  /// How the overview of every display's workspaces looks (`erwin overview`).
  package struct Overview: Equatable, Sendable {
    static let shrinkRange = 0.5...1.0
    static let spreadRange = 1.0...1.5
    static let blurRange = 0.0...30.0
    static let wrapAtRange = 0...12
    static let columnLengthRange = 1...12

    /// The share of its size each window keeps in a card.
    package var shrink: Double
    /// How far each window moves away from its card's centre: 1 leaves it where it is.
    package var spread: Double
    /// The blur on the wallpaper behind the cards, in points; 0 leaves it sharp.
    package var blur: Double
    package var pictures: OverviewPictures
    /// The most workspaces on one line of the overview; 0 never wraps.
    package var wrapAt: Int
    /// How many workspaces the overview's column shows on the vertical axis.
    package var columnLength: Int

    /// The defaults are the style's, so the two can't drift apart.
    package init(
      shrink: Double = OverviewStyle().shrink, spread: Double = OverviewStyle().spread,
      blur: Double = OverviewStyle().blur, pictures: OverviewPictures = OverviewStyle().pictures,
      wrapAt: Int = OverviewStyle().wrapAt, columnLength: Int = OverviewStyle().columnLength
    ) {
      self.shrink = shrink
      self.spread = spread
      self.blur = blur
      self.pictures = pictures
      self.wrapAt = wrapAt
      self.columnLength = columnLength
    }
  }
}

extension Config.Overview {
  init(_ value: TOMLValue) throws(ConfigError) {
    self = try Section.read("overview", value, into: Self(), Self.settings)
  }

  /// The keys of `[overview]`, and how each is read.
  static let settings: [Setting<Self>] = [
    Setting(
      "shrink",
      read: { overview, value, name throws(ConfigError) in
        overview.shrink = try Section.number(value, name, in: shrinkRange)
      }, write: { .float($0.shrink) }),
    Setting(
      "spread",
      read: { overview, value, name throws(ConfigError) in
        overview.spread = try Section.number(value, name, in: spreadRange)
      }, write: { .float($0.spread) }),
    Setting(
      "blur",
      read: { overview, value, name throws(ConfigError) in
        overview.blur = try Section.number(value, name, in: blurRange, unit: "points")
      }, write: { .float($0.blur) }),
    Setting(
      "pictures",
      read: { overview, value, name throws(ConfigError) in
        overview.pictures = try Section.choice(value, name)
      }, write: { .string($0.pictures.rawValue) }),
    Setting(
      "wrap-at",
      read: { overview, value, name throws(ConfigError) in
        overview.wrapAt = try Section.integer(value, name, in: wrapAtRange, unit: "workspaces")
      }, write: { .integer($0.wrapAt) }),
    Setting(
      "column-length",
      read: { overview, value, name throws(ConfigError) in
        overview.columnLength = try Section.integer(
          value, name, in: columnLengthRange, unit: "workspaces")
      }, write: { .integer($0.columnLength) }),
  ]
}

extension OverviewStyle {
  package init(_ config: Config) {
    self.init(
      shrink: config.overview.shrink, spread: config.overview.spread, blur: config.overview.blur,
      pictures: config.overview.pictures, duration: .milliseconds(config.animations.overview),
      wrapAt: config.overview.wrapAt, axis: config.workspaces.axis,
      columnLength: config.overview.columnLength, names: config.workspaces.names)
  }
}
