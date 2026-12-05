import ErwinCore

extension Config {
  /// How long windows take to move to their new places, in milliseconds; 0 moves them at once.
  package struct Animations: Equatable, Sendable {
    static let durationRange = 0...1000

    /// The windows of `erwin window swap`.
    package var swap: Int
    /// A window the drag preview moves to where a drop would put it.
    package var dragPreview: Int
    /// The windows that stay when one leaves the workspace.
    package var retile: Int
    /// The windows a drop moves into their slots, the dropped one included.
    package var drop: Int
    /// The overview opening out of the current workspace, and closing into the one chosen.
    package var overview: Int

    package init(
      swap: Int = 250, dragPreview: Int = 200, retile: Int = 250, drop: Int = 0,
      overview: Int = Int(OverviewStyle().duration / .milliseconds(1))
    ) {
      self.swap = swap
      self.dragPreview = dragPreview
      self.retile = retile
      self.drop = drop
      self.overview = overview
    }
  }
}

extension Config.Animations {
  init(_ value: TOMLValue) throws(ConfigError) {
    self = try Section.read("animations", value, into: Self(), Self.settings)
  }

  /// The keys of `[animations]`, and how each is read.
  static let settings: [Setting<Self>] = [
    swapSetting, dragPreviewSetting, retileSetting, dropSetting, overviewSetting,
  ]

  private static let swapSetting = Setting<Self>(
    "swap",
    read: { animations, value, name throws(ConfigError) in
      animations.swap = try Section.integer(value, name, in: durationRange, unit: "milliseconds")
    }, write: { .integer($0.swap) })

  private static let dragPreviewSetting = Setting<Self>(
    "drag-preview",
    read: { animations, value, name throws(ConfigError) in
      animations.dragPreview = try Section.integer(
        value, name, in: durationRange, unit: "milliseconds")
    }, write: { .integer($0.dragPreview) })

  private static let retileSetting = Setting<Self>(
    "retile",
    read: { animations, value, name throws(ConfigError) in
      animations.retile = try Section.integer(value, name, in: durationRange, unit: "milliseconds")
    }, write: { .integer($0.retile) })

  private static let dropSetting = Setting<Self>(
    "drop",
    read: { animations, value, name throws(ConfigError) in
      animations.drop = try Section.integer(value, name, in: durationRange, unit: "milliseconds")
    }, write: { .integer($0.drop) })

  private static let overviewSetting = Setting<Self>(
    "overview",
    read: { animations, value, name throws(ConfigError) in
      animations.overview = try Section.integer(
        value, name, in: durationRange, unit: "milliseconds")
    }, write: { .integer($0.overview) })
}
