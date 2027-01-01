import CoreGraphics
import Foundation

/// The workspaces as erwind leaves them when it restarts, so the next erwind can carry on where
/// it stopped instead of tiling everything onto the first workspace. Windows are identified by
/// their `WindowID`, which stays the same while the window lives.
package struct SavedState: Codable, Equatable, Sendable {
  /// Bumped whenever the format changes; a file with another version is ignored. Version 3 keeps
  /// every layout's state as one value; versions 1 and 2 kept each piece in a field of its own.
  /// Version 2 holds a row per display; version 1, with a single row, is still read.
  package static let currentVersion = 3
  /// The versions `read` accepts.
  package static let readableVersions = 1...3

  package struct SavedWorkspace: Codable, Equatable, Sendable {
    package var windows: [WindowID]
    /// `Workspace.members`, when some are hidden or floating: `windows` are the tiled ones, which
    /// the layout states go by. An older erwind ignores it: the hidden windows join the current
    /// workspace when they come back, and the floating ones, which are in `floated` too, float
    /// on no workspace.
    package var members: [WindowID]?
    /// The floating members, with where each was when the workspace last left the screen; missing
    /// in files from before floating windows belonged to a workspace.
    package var floating: [FloatingMember]?
    /// The windows of a workspace in the `float` layout, which float without being floating
    /// members, with where each was when the workspace last left the screen; missing in files
    /// from before the float layout, and for other layouts.
    package var floatingWindows: [FloatingMember]?
    package var focused: WindowID?
    /// `Workspace.focusedFloating`; missing in files from before floating windows belonged to a
    /// workspace.
    package var focusedFloating: WindowID?
    /// `Workspace.used`; missing in files from before it was kept.
    package var used: [WindowID]?
    package var layout: LayoutKind
    /// The window `Workspace.view` starts at; missing in files from before the strip.
    package var firstVisible: WindowID?
    /// The window `Workspace.view` ends at, when it ends at one. A separate field, so an erwind
    /// from before views that end at a column reads the file and fits the view itself.
    package var viewEnd: WindowID?
    /// Version 3.
    package var layoutStates: LayoutStates?
    /// Versions 1 and 2: `TallLayoutState.mainRatio`.
    package var mainRatio: Double?
    /// Versions 1 and 2: `TallLayoutState.rowWeights`; missing in files from before mouse
    /// resizing.
    package var rowWeights: [[Double]]?
    /// Versions 1 and 2: the windows' strip sizes; missing in files from before the strip.
    package var sizes: [SavedSize]?
    /// Versions 1 and 2: `GridLayoutState.weights`; missing in files from before the grid.
    package var grid: ColumnWeights?

    /// A workspace as erwind wrote it before version 3.
    package init(
      windows: [WindowID], focused: WindowID?, layout: LayoutKind, mainRatio: Double,
      rowWeights: [[Double]]? = nil, sizes: [SavedSize]? = nil, firstVisible: WindowID? = nil,
      grid: ColumnWeights? = nil
    ) {
      self.windows = windows
      self.focused = focused
      self.layout = layout
      self.mainRatio = mainRatio
      self.rowWeights = rowWeights
      self.sizes = sizes
      self.firstVisible = firstVisible
      self.grid = grid
    }

    init(_ workspace: Workspace) {
      windows = workspace.windows
      members = workspace.members == workspace.windows ? nil : workspace.members
      floating =
        workspace.floating.isEmpty
        ? nil
        : workspace.floating.map { FloatingMember(id: $0, frame: workspace.floatingFrame(of: $0)) }
      floatingWindows =
        workspace.placesWindows
        ? nil
        : workspace.members.filter { !workspace.flags(of: $0).contains(.floating) }
          .map { FloatingMember(id: $0, frame: workspace.floatingFrame(of: $0)) }
      focused = workspace.focused
      focusedFloating = workspace.focusedFloating
      used = workspace.used
      layout = workspace.layout
      switch workspace.view {
      case .start(let window): firstVisible = window
      case .end(let window): viewEnd = window
      case nil: break
      }
      layoutStates = workspace.layoutStates
    }

    /// Every window of the workspace, hidden and floating ones included.
    var allWindows: [WindowID] { members ?? windows }

    var states: LayoutStates {
      if let layoutStates { return layoutStates }
      let strip = StripLayoutState(
        columns: [], full: Set((sizes ?? []).filter { $0.size == "full" }.map(\.id)))
      return LayoutStates(
        tall: TallLayoutState(mainRatio: mainRatio ?? 0.5, rowWeights: rowWeights ?? []),
        grid: GridLayoutState(weights: grid ?? ColumnWeights()), strip: strip)
    }
  }

  /// A window's size in the strip layout (versions 1 and 2), from before the strip had columns.
  /// Only `full` is kept: pairing the quarters needs the window order.
  package struct SavedSize: Codable, Equatable, Sendable {
    package var id: WindowID
    /// `half`, `full` or `quarter`.
    package var size: String

    package init(id: WindowID, size: String) {
      self.id = id
      self.size = size
    }
  }

  /// One display's row: the display, its workspaces with their numbers, and the one on screen.
  package struct SavedDisplay: Codable, Equatable, Sendable {
    package var key: DisplayKey
    package var numbers: [Int]
    package var workspaces: [SavedWorkspace]
    package var currentIndex: Int

    package init(_ entry: DisplayRows.Entry) {
      key = entry.key
      numbers = entry.row.numbers
      workspaces = entry.row.workspaces.map(SavedWorkspace.init)
      currentIndex = entry.row.currentIndex
    }
  }

  /// Where a workspace belongs when its display is connected.
  package struct SavedHome: Codable, Equatable, Sendable {
    package var number: Int
    package var home: WorkspaceHome
  }

  /// The app a window belongs to.
  package struct WindowApp: Codable, Equatable, Sendable {
    package var id: WindowID
    package var processID: Int32
    /// What `WindowMatch` finds a window by after a reboot; missing in files from before it was
    /// saved, and for an app without one.
    package var bundleID: String?

    package init(id: WindowID, processID: Int32, bundleID: String? = nil) {
      self.id = id
      self.processID = processID
      self.bundleID = bundleID
    }
  }

  /// A floating member of a workspace, and where it comes back to.
  package struct FloatingMember: Codable, Equatable, Sendable {
    package var id: WindowID
    package var frame: CGRect?
  }

  /// Where a window was before erwind first moved it.
  package struct OriginalFrame: Codable, Equatable, Sendable {
    package var id: WindowID
    package var frame: CGRect

    package init(id: WindowID, frame: CGRect) {
      self.id = id
      self.frame = frame
    }
  }

  package var version: Int
  /// Each display's row (version 2).
  package var displays: [SavedDisplay]?
  /// Each workspace's home (version 2).
  package var homes: [SavedHome]?
  /// The display commands acted on (version 2).
  package var focusedDisplay: DisplayKey?
  /// The single row of version 1.
  package var workspaces: [SavedWorkspace]?
  /// 0-based, like `WorkspaceRow.currentIndex` (version 1).
  package var currentIndex: Int?
  /// Every floated window, on a workspace or not, so an older erwind keeps them all floated.
  package var floated: [WindowID]
  package var tilingEnabled: Bool
  package var originalFrames: [OriginalFrame]
  /// Windows that have been tiled, so app assignments leave them alone; missing in files from
  /// before app assignments.
  package var seen: [WindowID]?
  /// When the previous erwind wrote the file; missing in files from before 0.1.0.
  package var writtenAt: Date?
  /// Each window's app, which keeps its process ID across a restart: a window that appears late
  /// with the ID of one handed over is only taken for it if it is the same app's. Missing in
  /// files from before late windows were taken over.
  package var apps: [WindowApp]?

  /// The boot the file was written in. Window IDs never repeat within a boot and start again
  /// after a reboot (`macos-behaviour.md`, Window IDs), so the file names the same windows only in
  /// the same boot. Missing in files from before it was saved.
  package var bootSession: String?

  /// Whether the file names the windows of `boot`: one written in it, or one that doesn't say
  /// (an older erwind's hand-over), and any file when the boot isn't known; `read` accepts those
  /// only when they are seconds old.
  package func isFromBoot(_ boot: String?) -> Bool {
    guard let bootSession, let boot else { return true }
    return bootSession == boot
  }

  /// How old a file without `bootSession` may be when it is read. Only an older erwind's hand-over
  /// writes one, which takes seconds; an older file may be from another boot, where its window
  /// IDs name unrelated windows.
  package static let maximumAge: TimeInterval = 60

  package init(
    rows: DisplayRows, floated: Set<WindowID>, tilingEnabled: Bool,
    originalFrames: [WindowID: CGRect], seen: Set<WindowID> = [],
    apps: [WindowApp] = []
  ) {
    version = Self.currentVersion
    displays = rows.entries.map(SavedDisplay.init)
    homes = rows.homes.keys.sorted().compactMap { number in
      rows.homes[number].map { SavedHome(number: number, home: $0) }
    }
    focusedDisplay = rows.focusedKey
    self.floated = floated.union(rows.floatingWindows).sorted()
    self.tilingEnabled = tilingEnabled
    self.originalFrames = originalFrames.keys.sorted().compactMap { windowID in
      originalFrames[windowID].map { OriginalFrame(id: windowID, frame: $0) }
    }
    self.seen = seen.sorted()
    self.apps = apps.sorted { $0.id < $1.id }
  }

  /// A version 1 state, with one row, as an erwind from before several displays wrote it.
  package init(
    row: WorkspaceRow, floated: Set<WindowID>, tilingEnabled: Bool,
    originalFrames: [WindowID: CGRect], seen: Set<WindowID> = []
  ) {
    self.init(
      rows: DisplayRows(keys: [], configured: []), floated: floated,
      tilingEnabled: tilingEnabled, originalFrames: originalFrames, seen: seen)
    version = 1
    displays = nil
    homes = nil
    focusedDisplay = nil
    workspaces = row.workspaces.map(SavedWorkspace.init)
    currentIndex = row.currentIndex
    apps = nil
  }

  /// The windows the previous erwind had tiled. A file from before app assignments doesn't
  /// list them, so every window it mentions counts.
  package var seenWindows: Set<WindowID> {
    if let seen { return Set(seen) }
    let saved = (workspaces ?? []) + (displays ?? []).flatMap(\.workspaces)
    return Set(saved.flatMap(\.windows) + floated)
  }

  package var floatedOnNoWorkspace: Set<WindowID> {
    Set(floated).subtracting(numberedWorkspaces.flatMap(\.workspace.allWindows))
  }

  /// Every saved workspace with its number. A version 1 file numbers its row from 1.
  package var numberedWorkspaces: [(number: Int, workspace: SavedWorkspace)] {
    guard let displays else {
      return (workspaces ?? []).enumerated().map { (number: $0.offset + 1, workspace: $0.element) }
    }
    return displays.flatMap { saved in
      zip(saved.numbers, saved.workspaces).map { (number: $0.0, workspace: $0.1) }
    }
  }

  /// A row of `count` workspaces holding the saved windows of a version 1 file that still exist
  /// (`exists`), in their saved order, with their focus, layout, ratio, row weights, strip columns
  /// and view. Saved workspaces beyond `count` are merged into the last one, as
  /// `WorkspaceRow.setCount` does.
  package func row(count: Int, keeping exists: (WindowID) -> Bool) -> WorkspaceRow {
    let workspaces = workspaces ?? []
    var row = WorkspaceRow(count: max(count, workspaces.count))
    for (index, saved) in workspaces.enumerated() where index < row.count {
      row[index] = saved.workspace(keeping: exists)
    }
    let currentIndex = currentIndex ?? 0
    row.select(currentIndex < row.count ? currentIndex : 0)
    row.setCount(count)
    return row
  }

  /// The rows as saved, holding only windows that still exist (`exists`). A version 1 file gives
  /// one row of `count` workspaces (see `row(count:keeping:)`) on a display not yet known, which
  /// the next sync puts on the primary display.
  package func rows(count: Int, keeping exists: (WindowID) -> Bool) -> DisplayRows {
    guard let displays else {
      let row = row(count: count, keeping: exists)
      return DisplayRows(
        entries: [DisplayRows.Entry(key: DisplayRows.unknownDisplay, row: row)],
        homes: Dictionary(uniqueKeysWithValues: row.numbers.map { ($0, .configured(1)) }),
        focusedKey: nil)
    }
    let entries = displays.map { saved in
      var row = WorkspaceRow(numbers: saved.numbers)
      for (index, workspace) in saved.workspaces.enumerated() where index < row.count {
        row[index] = workspace.workspace(keeping: exists)
      }
      row.select(saved.currentIndex < row.count ? saved.currentIndex : 0)
      return DisplayRows.Entry(key: saved.key, row: row)
    }
    let homes = Dictionary(
      (self.homes ?? []).map { ($0.number, $0.home) }, uniquingKeysWith: { first, _ in first })
    return DisplayRows(entries: entries, homes: homes, focusedKey: focusedDisplay)
  }

  // MARK: - File

  /// Writes the state to `path` (replacing any earlier file), creating the directory if needed.
  package func write(to path: String) throws(SavedStateError) {
    let url = URL(fileURLWithPath: path)
    do {
      try FileManager.default.createDirectory(
        at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      let encoder = JSONEncoder()
      encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
      try encoder.encode(self).write(to: url, options: .atomic)
    } catch {
      throw .unwritable(path: path, reason: error.localizedDescription)
    }
  }

  /// Reads the state at `path`: `nil` if there is no file, an error if it can't be used. A file
  /// from another boot is read too (`isFromBoot`). A file that doesn't say its boot is refused
  /// when written more than `maximumAge` before `now`, and so is any file when the boot isn't
  /// known.
  package static func read(
    from path: String, bootSession: String? = nil, now: Date = Date()
  ) throws(SavedStateError) -> SavedState? {
    guard FileManager.default.fileExists(atPath: path) else { return nil }
    let state: SavedState
    do {
      let data = try Data(contentsOf: URL(fileURLWithPath: path))
      state = try JSONDecoder().decode(SavedState.self, from: data)
    } catch {
      throw .unreadable(path: path, reason: error.localizedDescription)
    }
    guard readableVersions.contains(state.version) else {
      throw .unknownVersion(path: path, version: state.version)
    }
    if state.bootSession == nil || bootSession == nil, let writtenAt = state.writtenAt,
      now.timeIntervalSince(writtenAt) > maximumAge
    {
      throw .stale(path: path, writtenAt: writtenAt)
    }
    return state
  }
}

extension SavedState.SavedWorkspace {
  /// The workspace as saved, with only the windows that still exist (`exists`). A window that
  /// is gone leaves its layout states as a closed window does, a hidden one from its place.
  func workspace(keeping exists: (WindowID) -> Bool) -> Workspace {
    var states = self.states
    var remaining = windows
    for windowID in allWindows where !exists(windowID) {
      if remaining.contains(windowID) { states.leave(windowID, from: remaining) }
      states.remove(windowID, from: allWindows.filter { remaining.contains($0) || $0 == windowID })
      remaining.removeAll { $0 == windowID }
    }
    states.keepPlaces(of: Set(allWindows.filter(exists)))
    var workspace = Workspace(layout: layout, layoutStates: states, windows: remaining)
    for windowID in (used ?? []).reversed() { workspace.setFocus(windowID) }
    if let focused { workspace.setFocus(focused) }
    if let viewEnd {
      workspace.scroll(to: .end(viewEnd))
    } else if let firstVisible {
      workspace.scroll(to: .start(firstVisible))
    }
    let all = allWindows
    let floatingFrames = Dictionary(
      (floating ?? []).map { ($0.id, $0.frame) }, uniquingKeysWith: { first, _ in first })
    for (index, windowID) in all.enumerated().reversed()
    where !windows.contains(windowID) && exists(windowID) {
      // A floating window whose app is hidden is flagged hidden by the next sync.
      let isFloating = floatingFrames.keys.contains(windowID)
      workspace.insert(
        windowID, flagged: isFloating ? .floating : .hidden,
        before: all[(index + 1)...].first(where: workspace.holds))
    }
    workspace.rememberFloatingFrames(
      (floatingFrames.compactMap { windowID, frame in
        frame.map { Placement(id: windowID, frame: $0) }
      })
        + (floatingWindows ?? []).compactMap { member in
          member.frame.map { Placement(id: member.id, frame: $0) }
        })
    if let focusedFloating { workspace.setFocus(focusedFloating) }
    return workspace
  }
}
