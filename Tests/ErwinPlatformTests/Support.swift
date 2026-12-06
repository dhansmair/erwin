import CoreGraphics
import ErwinCore
import ErwinServer
import ErwinTestSupport
import IOSurface
import Testing

@testable import ErwinPlatform

/// A `MacWindowSystem` over the fake clients, with the events it sent so far.
@MainActor
final class WindowSystemHarness {
  let accessibility = FakeAXClient()
  let workspace = FakeWorkspaceClient()
  let screenLock = FakeScreenLock()
  let clock = TestClock()
  let windowSystem: MacWindowSystem
  private var events: [WindowEvent] = []

  init() {
    windowSystem = MacWindowSystem(
      client: accessibility, workspace: workspace, clock: clock, screenLock: screenLock)
    let stream = windowSystem.events
    Task { [weak self] in
      for await event in stream { self?.events.append(event) }
    }
  }

  /// An app with windows, running before the window system starts.
  func addApp(_ processID: pid_t, name: String = "App", windows: [UInt32] = []) {
    workspace.add(processID, name: name)
    for id in windows { accessibility.addWindow(id: id, frame: Self.frame(of: id), in: processID) }
  }

  func start() async {
    windowSystem.start()
    await settle()
  }

  /// The events sent since the last call.
  func takeEvents() async -> [WindowEvent] {
    await settle()
    defer { events = [] }
    return events
  }

  /// A frame of its own for each window, so a test can tell them apart.
  nonisolated static func frame(of id: UInt32) -> CGRect {
    CGRect(x: 100 * CGFloat(id), y: 50, width: 400, height: 300)
  }
}

extension [WindowEvent] {
  /// Who took whose place.
  var replaced: [TabTrace.Replacement] {
    compactMap { event in
      guard case .replaced(let old, let new) = event else { return nil }
      return TabTrace.Replacement(old: old.rawValue, new: new.id.rawValue)
    }
  }

  var tabbed: [UInt32] {
    compactMap { if case .tabbed(let id) = $0 { id.rawValue } else { nil } }
  }

  /// The windows created, by id.
  var created: [UInt32] {
    compactMap { if case .created(let info) = $0 { info.id.rawValue } else { nil } }
  }

  var destroyed: [UInt32] {
    compactMap { if case .destroyed(let id) = $0 { id.rawValue } else { nil } }
  }

  var updated: [WindowInfo] {
    compactMap { if case .updated(let info) = $0 { info } else { nil } }
  }

  /// The windows of each report of several together.
  var updatedTogether: [[WindowInfo]] {
    compactMap { if case .updatedTogether(let infos) = $0 { infos } else { nil } }
  }

  var focused: [UInt32?] {
    reduce(into: []) { ids, event in
      if case .focused(let id) = event { ids.append(id?.rawValue) }
    }
  }
}

/// Two frames for `TabGroups`' tests: the tabs of one group share `frame`.
enum TabFrames {
  static let frame = CGRect(x: 100, y: 50, width: 400, height: 300)
  static let elsewhere = CGRect(x: 700, y: 50, width: 400, height: 300)
}

/// What `AXWindows` lists, every window in `TabFrames.frame` unless `frames` says otherwise.
func tabListing(_ counts: [UInt32: Int], frames: [UInt32: CGRect] = [:]) -> TabGroups.Listing {
  TabGroups.Listing(
    windows: Set(counts.keys.map(WindowID.init)),
    tabCounts: Dictionary(uniqueKeysWithValues: counts.map { (WindowID($0.key), $0.value) }),
    frames: Dictionary(
      uniqueKeysWithValues: counts.keys.map { (WindowID($0), frames[$0] ?? TabFrames.frame) }))
}

/// The windows tracked, each last read in `TabFrames.frame` unless `frames` says otherwise.
func trackedTabs(_ ids: UInt32..., frames: [UInt32: CGRect] = [:]) -> TabGroups.Tracked {
  TabGroups.Tracked(
    ids: Set(ids.map(WindowID.init)),
    frames: Dictionary(
      uniqueKeysWithValues: ids.map { (WindowID($0), frames[$0] ?? TabFrames.frame) }))
}

func tabReplaced(_ old: UInt32, with new: UInt32) -> TabGroups.Change {
  .replaced(WindowID(old), with: WindowID(new))
}

/// A small frame, as a window's stream sends it.
func streamFrame() throws -> IOSurfaceRef {
  let properties: [CFString: Any] = [
    kIOSurfaceWidth: 4, kIOSurfaceHeight: 4, kIOSurfaceBytesPerElement: 4,
  ]
  return try #require(IOSurfaceCreate(properties as CFDictionary))
}
