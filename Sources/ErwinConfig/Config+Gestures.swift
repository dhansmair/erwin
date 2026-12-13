import ErwinCore

extension Config {
  /// Trackpad gestures: which swipe does what, and how far the fingers travel for it.
  package struct Gestures: Equatable, Sendable {
    static let swipeDistanceRange = 0.1...1.0
    static let overviewDistanceRange = 0.1...1.0

    package var bindings: GestureBindings
    /// How far the fingers travel to slide a whole workspace across or scroll the view a display
    /// width: in trackpad widths for a swipe sideways, in trackpad heights for one up or down.
    package var swipeDistance: Double
    /// How far the fingers travel to open or close the overview the whole way; past half of it,
    /// it opens or closes when they lift.
    package var overviewDistance: Double

    package init(
      bindings: GestureBindings = GestureBindings(), swipeDistance: Double = 0.3,
      overviewDistance: Double = 0.25
    ) {
      self.bindings = bindings
      self.swipeDistance = swipeDistance
      self.overviewDistance = overviewDistance
    }
  }

  /// The overview opens on any workspace, so its gestures can't also switch or scroll; which
  /// gesture a binding without a direction is depends on `workspaces.axis`, so this is checked
  /// once both sections are read.
  func checkGestures() throws(ConfigError) {
    let axis = workspaces.axis
    guard let clash = gestures.bindings.clash(on: axis) else { return }
    let gesture = "swipe-\(clash.gesture.fingers)-\(clash.gesture.direction.rawValue)"
    throw .invalid(
      "gestures.overview takes \(gesture), which gestures.\(clash.action.rawValue) takes too with "
        + "workspaces.axis = \"\(axis.rawValue)\": give the overview other fingers or a direction")
  }
}

extension Config.Gestures {
  init(_ value: TOMLValue) throws(ConfigError) {
    if case .table(let table) = value { try Self.rejectRemoved(table) }
    self = try Section.read("gestures", value, into: Self(), Self.settings)
  }

  /// The settings the bindings replaced, named with what took their place: a config written for
  /// them would otherwise only hear of an unknown setting.
  private static func rejectRemoved(_ table: [String: TOMLValue]) throws(ConfigError) {
    for key in ["swipe", "fingers"] where table[key] != nil {
      throw .invalid(
        "gestures.\(key) was replaced by gestures.workspaces and gestures.scroll, each a swipe "
          + "such as \"swipe-3\" or \"swipe-4\", or \"off\"")
    }
    if case .boolean = table["overview"] {
      throw .invalid("gestures.overview is now a swipe such as \"swipe-4\", or \"off\"")
    }
  }

  /// The keys of `[gestures]`, and how each is read.
  static let settings: [Setting<Self>] =
    GestureAction.allCases.map(binding) + [
      Setting(
        "swipe-distance",
        read: { gestures, value, name throws(ConfigError) in
          gestures.swipeDistance = try Section.number(
            value, name, in: Self.swipeDistanceRange, unit: "trackpad widths")
        }, write: { .float($0.swipeDistance) }),
      Setting(
        "overview-distance",
        read: { gestures, value, name throws(ConfigError) in
          gestures.overviewDistance = try Section.number(
            value, name, in: Self.overviewDistanceRange, unit: "trackpad heights")
        }, write: { .float($0.overviewDistance) }),
    ]

  private static let off = "off"

  private static func binding(_ action: GestureAction) -> Setting<Self> {
    Setting(
      action.rawValue,
      read: { gestures, value, name throws(ConfigError) in
        gestures.bindings[action] = try bindings(value, name)
      },
      write: { gestures in
        let bindings = gestures.bindings[action]
        switch bindings.count {
        case 0: return .string(off)
        case 1: return .string(bindings[0].rawValue)
        default: return .array(bindings.map { .string($0.rawValue) })
        }
      })
  }

  /// A gesture, a list of them, or "off" for none.
  private static func bindings(_ value: TOMLValue, _ name: String) throws(ConfigError)
    -> [GestureBinding]
  {
    let names = GestureBinding.all.map { "\"\($0.rawValue)\"" }.joined(separator: ", ")
    let message = "\(name) must be \"\(off)\", one of \(names), or a list of them"
    switch value {
    case .string(off): return []
    case .string(let text):
      guard let binding = GestureBinding(rawValue: text) else { throw .invalid(message) }
      return [binding]
    case .array(let values):
      var bindings: [GestureBinding] = []
      for value in values {
        guard case .string(let text) = value, let binding = GestureBinding(rawValue: text) else {
          throw .invalid(message)
        }
        bindings.append(binding)
      }
      return bindings
    default: throw .invalid(message)
    }
  }
}
