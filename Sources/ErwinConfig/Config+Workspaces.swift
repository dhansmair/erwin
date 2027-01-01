import ErwinCore

extension Config {
  /// The workspaces of each display.
  package struct Workspaces: Equatable, Sendable {
    static let countRange = 1...10

    /// How many workspaces a display's row has.
    package var count: Int
    package var showsNotice: Bool
    package var axis: WorkspaceAxis

    package init(
      count: Int = WorkspaceRow.defaultCount, showsNotice: Bool = false,
      axis: WorkspaceAxis = .horizontal
    ) {
      self.count = count
      self.showsNotice = showsNotice
      self.axis = axis
    }
  }
}

extension Config.Workspaces {
  init(_ value: TOMLValue) throws(ConfigError) {
    self = try Section.read("workspaces", value, into: Self(), Self.settings)
  }

  /// The keys of `[workspaces]`, and how each is read.
  static let settings: [Setting<Self>] = [count, notice, axis]

  private static let count = Setting<Self>(
    "count",
    read: { workspaces, value, name throws(ConfigError) in
      workspaces.count = try Section.integer(value, name, in: countRange)
    }, write: { .integer($0.count) })

  private static let notice = Setting<Self>(
    "notice",
    read: { workspaces, value, name throws(ConfigError) in
      workspaces.showsNotice = try Section.boolean(value, name)
    }, write: { .boolean($0.showsNotice) })

  private static let axis = Setting<Self>(
    "axis",
    read: { workspaces, value, name throws(ConfigError) in
      workspaces.axis = try Section.choice(value, name)
    }, write: { .string($0.axis.rawValue) })
}
