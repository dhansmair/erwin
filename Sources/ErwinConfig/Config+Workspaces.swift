import ErwinCore
import Foundation

extension Config {
  /// The workspaces of each display.
  package struct Workspaces: Equatable, Sendable {
    static let countRange = 1...10

    /// How many workspaces a display's row has.
    package var count: Int
    package var showsNotice: Bool
    package var axis: WorkspaceAxis
    /// What a workspace is called on screen instead of its number, by number.
    package var names: [Int: String]

    package init(
      count: Int = WorkspaceRow.defaultCount, showsNotice: Bool = false,
      axis: WorkspaceAxis = .horizontal, names: [Int: String] = [:]
    ) {
      self.count = count
      self.showsNotice = showsNotice
      self.axis = axis
      self.names = names
    }
  }
}

extension Config.Workspaces {
  init(_ value: TOMLValue) throws(ConfigError) {
    guard case .table(let table) = value else {
      self = try Section.read("workspaces", value, into: Self(), Self.settings)
      return
    }
    let isNumbered = { (key: String) in Int(key) != nil }
    self = try Section.read(
      "workspaces", .table(table.filter { !isNumbered($0.key) }), into: Self(), Self.settings)
    names = try Self.names(table.filter { isNumbered($0.key) })
  }

  /// As the file would set it: the settings of every workspace, and a table for each named one.
  var document: TOMLValue {
    guard case .table(var table) = Section.document(self, Self.settings) else { return .table([:]) }
    for (number, name) in names {
      table[String(number)] = Section.document(Entry(name: name), Entry.settings)
    }
    return .table(table)
  }

  private static func names(_ tables: [String: TOMLValue]) throws(ConfigError) -> [Int: String] {
    let range = Config.workspaceNumberRange
    var names: [Int: String] = [:]
    for (key, value) in tables.sorted(by: { $0.key < $1.key }) {
      guard let number = Int(key), range.contains(number), String(number) == key else {
        throw .invalid(
          "workspaces.\(key): name a workspace by its number, \(range.lowerBound) to "
            + "\(range.upperBound)")
      }
      names[number] =
        try Section.read("workspaces.\(key)", value, into: Entry(), Entry.settings).name
    }
    return names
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

extension Config.Workspaces {
  /// `[workspaces.<n>]`: what the config file sets for one workspace.
  struct Entry {
    static let longestName = 30

    var name: String?

    /// The keys of a workspace's table, and how each is read.
    static let settings: [Setting<Self>] = [
      Setting(
        "name",
        read: { entry, value, setting throws(ConfigError) in
          guard case .string(let text) = value, text.count <= longestName,
            !text.contains(where: \.isNewline)
          else {
            throw .invalid("\(setting) must be one line of at most \(longestName) characters")
          }
          let name = text.trimmingCharacters(in: .whitespaces)
          entry.name = name.isEmpty ? nil : name
        }, write: { $0.name.map(TOMLValue.string) })
    ]
  }
}
