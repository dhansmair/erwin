import CoreGraphics
import ErwinCore

extension Config {
  /// Which layouts `layout next` goes through, and the layout new workspaces start with.
  package struct Layouts: Equatable, Sendable {
    /// The layouts `layout next` goes through, in order: never empty, without repeats. Any
    /// layout can still be chosen by name.
    package var cycle: [LayoutKind]
    /// The layout a new workspace starts with (`default` in the file).
    package var initial: LayoutKind
    /// Whether choosing a layout briefly shows its name in the middle of the display (`notice` in
    /// the file).
    package var showsNotice: Bool
    package var pages: Pages

    package init(
      cycle: [LayoutKind] = LayoutKind.defaultCycle, initial: LayoutKind = .tall,
      showsNotice: Bool = true, pages: Pages = Pages()
    ) {
      self.cycle = cycle.isEmpty ? LayoutKind.defaultCycle : cycle
      self.initial = initial
      self.showsNotice = showsNotice
      self.pages = pages
    }
  }
}

extension Config.Layouts {
  init(_ value: TOMLValue) throws(ConfigError) {
    self = try Section.read("layouts", value, into: Self(), Self.settings)
  }

  /// The keys of `[layouts]`, and how each is read.
  static let settings: [Setting<Self>] = [
    Setting(
      "cycle",
      read: { layouts, value, name throws(ConfigError) in
        layouts.cycle = try Self.cycle(value, name)
      }, write: { .array($0.cycle.map { .string($0.rawValue) }) }),
    Setting(
      "default",
      read: { layouts, value, name throws(ConfigError) in
        layouts.initial = try Self.layout(value, name)
      }, write: { .string($0.initial.rawValue) }),
    Setting(
      "notice",
      read: { layouts, value, name throws(ConfigError) in
        layouts.showsNotice = try Section.boolean(value, name)
      }, write: { .boolean($0.showsNotice) }),
    Setting(
      "pages",
      read: { layouts, value, name throws(ConfigError) in
        layouts.pages = try Section.read(name, value, into: Pages(), Pages.settings)
      }, write: { Section.document($0.pages, Pages.settings) }),
  ]
}

extension Config.Layouts {
  private static var names: String {
    LayoutKind.allCases.map { "\"\($0.rawValue)\"" }.joined(separator: ", ")
  }

  static func layout(_ value: TOMLValue, _ name: String) throws(ConfigError) -> LayoutKind {
    guard case .string(let text) = value, let kind = LayoutKind(rawValue: text) else {
      throw .invalid("\(name) must be one of \(names)")
    }
    return kind
  }

  static func cycle(_ value: TOMLValue, _ name: String) throws(ConfigError) -> [LayoutKind] {
    let message = "\(name) must list layouts from \(names), like [\"tall\", \"full\"]"
    guard case .array(let values) = value, !values.isEmpty else { throw .invalid(message) }
    var cycle: [LayoutKind] = []
    for value in values {
      guard case .string(let text) = value, let kind = LayoutKind(rawValue: text) else {
        throw .invalid(message)
      }
      guard !cycle.contains(kind) else { throw .invalid("\(name) lists \(text) twice") }
      cycle.append(kind)
    }
    return cycle
  }
}

extension LayoutGaps {
  package init(_ gaps: Config.Gaps) {
    self.init(inner: CGFloat(gaps.inner), outer: CGFloat(gaps.outer))
  }
}

extension Config.Layouts {
  /// How many windows a page of the `pages` layout takes.
  package struct Pages: Equatable, Sendable {
    static let rowsRange = 1...4
    static let maxColumnsRange = 2...3
    static let minColumnsRange = 1...3

    package var rows: Int
    package var maxColumns: Int
    /// `maxColumns` comes first where this is more.
    package var minColumns: Int

    package init(rows: Int = 2, maxColumns: Int = 2, minColumns: Int = 2) {
      self.rows = rows
      self.maxColumns = maxColumns
      self.minColumns = minColumns
    }
  }
}

extension Config.Layouts.Pages {
  /// The keys of `[layouts.pages]`, and how each is read.
  static let settings: [Setting<Self>] = [
    Setting(
      "rows",
      read: { pages, value, name throws(ConfigError) in
        pages.rows = try Section.integer(value, name, in: rowsRange)
      }, write: { .integer($0.rows) }),
    Setting(
      "max-columns",
      read: { pages, value, name throws(ConfigError) in
        pages.maxColumns = try Section.integer(value, name, in: maxColumnsRange)
      }, write: { .integer($0.maxColumns) }),
    Setting(
      "min-columns",
      read: { pages, value, name throws(ConfigError) in
        pages.minColumns = try Section.integer(value, name, in: minColumnsRange)
      }, write: { .integer($0.minColumns) }),
  ]
}

extension PageLimits {
  package init(_ pages: Config.Layouts.Pages) {
    self.init(rows: pages.rows, columns: pages.maxColumns, minColumns: pages.minColumns)
  }
}
