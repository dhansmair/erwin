import CoreGraphics

/// The part of a hand-over whose windows weren't there when the next erwind took it over: their
/// app answered late, or the screen was locked (macOS then shows no windows at all). Each window
/// gets its place back when it appears. A window that turns up with a handed-over ID but another
/// app's process ID is a new window, which the state no longer waits for.
///
/// After a reboot no ID means anything: the one window an app had is waited for by the app
/// instead, until `expireAppSlots`.
package struct LateHandOver: Equatable, Sendable {
  /// What it did with the windows given to `restore`.
  package struct Outcome: Equatable, Sendable {
    /// The windows put back.
    package var restored: [WindowID] = []
    /// Where the windows put back were before erwind first moved them.
    package var originalFrames: [WindowID: CGRect] = [:]
  }

  private struct Expected: Equatable, Sendable {
    /// `nil` in files from before the state named each window's app.
    let processID: Int32?
    /// Its workspace; `nil` for a window floated on none.
    let place: Place?
    let originalFrame: CGRect?
  }

  /// A window after another on its workspace: one known by its ID, or the window that took an
  /// app's slot, once one has.
  private enum Follower: Equatable, Sendable {
    case window(WindowID)
    case appSlot(String)
  }

  private struct Place: Equatable, Sendable {
    let number: Int
    /// The windows after it on its workspace, in order: it goes back before the first of them
    /// that is there, so a workspace that comes back one window at a time keeps its order.
    let followers: [Follower]
    let wasFocused: Bool
    let isFloating: Bool
    let floatingFrame: CGRect?

    init(
      _ windowID: WindowID, number: Int, in workspace: SavedState.SavedWorkspace,
      followers: [Follower]
    ) {
      self.number = number
      self.followers = followers
      wasFocused = workspace.focused == windowID || workspace.focusedFloating == windowID
      let floating = workspace.floating ?? []
      isFloating = floating.contains { $0.id == windowID }
      floatingFrame =
        (floating + (workspace.floatingWindows ?? [])).first { $0.id == windowID }?
        .frame
    }
  }

  private enum AppSlot: Equatable, Sendable {
    case workspace(Place)
    case floatedOnNoWorkspace
  }

  private var expected: [WindowID: Expected] = [:]
  private var expectedByApp: [String: AppSlot] = [:]
  /// The window that took each app's slot.
  private var takenByApp: [String: WindowID] = [:]

  package init() {}

  /// What `saved` names beyond the windows in `taken`.
  package init(_ saved: SavedState, taken: Set<WindowID>) {
    let frames = Dictionary(
      saved.originalFrames.map { ($0.id, $0.frame) }, uniquingKeysWith: { first, _ in first })
    let processIDs = Dictionary(
      (saved.apps ?? []).map { ($0.id, $0.processID) }, uniquingKeysWith: { first, _ in first })
    for (number, workspace) in saved.numberedWorkspaces {
      let all = workspace.allWindows
      for (index, windowID) in all.enumerated() where !taken.contains(windowID) {
        let place = Place(
          windowID, number: number, in: workspace,
          followers: all[(index + 1)...].map(Follower.window))
        expected[windowID] = Expected(
          processID: processIDs[windowID], place: place, originalFrame: frames[windowID])
      }
    }
    for windowID in saved.floatedOnNoWorkspace where !taken.contains(windowID) {
      expected[windowID] = Expected(
        processID: processIDs[windowID], place: nil, originalFrame: frames[windowID])
    }
  }

  /// What `saved`, written in another boot, names beyond the windows `matches` found: each
  /// window of `waiting` is expected by its app. It goes back before the first window after it
  /// that is there: one that was matched, or one whose app took its slot.
  package init(
    _ saved: SavedState, carriedOver matches: [WindowID: WindowID], waiting: [WindowID: String]
  ) {
    for (number, workspace) in saved.numberedWorkspaces {
      let all = workspace.allWindows
      for (index, windowID) in all.enumerated() {
        guard let bundleID = waiting[windowID] else { continue }
        expectedByApp[bundleID] = .workspace(
          Place(
            windowID, number: number, in: workspace,
            followers: all[(index + 1)...].compactMap { follower in
              matches[follower].map(Follower.window) ?? waiting[follower].map(Follower.appSlot)
            }))
      }
    }
    for windowID in saved.floatedOnNoWorkspace {
      guard let bundleID = waiting[windowID] else { continue }
      expectedByApp[bundleID] = .floatedOnNoWorkspace
    }
  }

  package var isEmpty: Bool { expected.isEmpty && expectedByApp.isEmpty }

  package var count: Int { expected.count + expectedByApp.count }

  package var appSlotCount: Int { expectedByApp.count }

  /// Stops waiting for windows by their app: a window that opens now is a new one.
  package mutating func expireAppSlots() {
    expectedByApp = [:]
  }

  /// Puts the windows of `windows` that it waits for back: one floated on no workspace into
  /// `floatedWindows`, the others onto their workspace in `rows`. One that can't be tiled yet (it
  /// appears before it can) waits.
  @discardableResult
  package mutating func restore(
    _ windows: [WindowInfo], into rows: inout DisplayRows,
    floated floatedWindows: inout Set<WindowID>
  ) -> Outcome {
    var outcome = Outcome()
    for window in windows {
      guard let expected = expected[window.id] else {
        takeAppSlot(for: window, into: &rows, floated: &floatedWindows, outcome: &outcome)
        continue
      }
      if let processID = expected.processID, processID != window.processID {
        self.expected[window.id] = nil
        continue
      }
      guard let place = expected.place else {
        self.expected[window.id] = nil
        floatedWindows.insert(window.id)
        outcome.note(window.id, originalFrame: expected.originalFrame)
        continue
      }
      // A hidden window takes its place at once, without a slot: the sync decides when it shows.
      guard window.isTileable || (window.isAway && window.kind == .standard) else { continue }
      self.expected[window.id] = nil
      if put(window, back: place, into: &rows) {
        outcome.note(window.id, originalFrame: expected.originalFrame)
      }
    }
    return outcome
  }

  /// A window of an app waited for that is on no workspace goes to the app's place.
  private mutating func takeAppSlot(
    for window: WindowInfo, into rows: inout DisplayRows,
    floated floatedWindows: inout Set<WindowID>, outcome: inout Outcome
  ) {
    guard let bundleID = window.bundleID, let slot = expectedByApp[bundleID],
      rows.location(holding: window.id) == nil, !floatedWindows.contains(window.id)
    else { return }
    switch slot {
    case .floatedOnNoWorkspace:
      guard window.kind == .standard else { return }
      expectedByApp[bundleID] = nil
      floatedWindows.insert(window.id)
      outcome.note(window.id, originalFrame: nil)
    case .workspace(let place):
      guard window.isTileable || (window.isAway && window.kind == .standard) else { return }
      expectedByApp[bundleID] = nil
      if put(window, back: place, into: &rows) {
        takenByApp[bundleID] = window.id
        outcome.note(window.id, originalFrame: nil)
      }
    }
  }

  private func put(
    _ window: WindowInfo, back place: Place, into rows: inout DisplayRows
  ) -> Bool {
    guard rows.location(holding: window.id) == nil,
      let location = rows.location(ofNumber: place.number)
    else { return false }
    var workspace = rows[location.position][location.index]
    let followers = place.followers.lazy.compactMap { follower -> WindowID? in
      switch follower {
      case .window(let windowID): windowID
      case .appSlot(let bundleID): takenByApp[bundleID]
      }
    }
    if place.isFloating || window.isAway {
      // A floating window whose app is hidden is flagged hidden by the next sync.
      workspace.insert(
        window.id, flagged: place.isFloating ? .floating : .hidden,
        before: followers.first(where: workspace.holds))
      if let frame = place.floatingFrame {
        workspace.rememberFloatingFrames([Placement(id: window.id, frame: frame)])
      }
      if place.wasFocused { workspace.setFocus(window.id) }
    } else {
      workspace.insert(window.id, before: followers.first(where: workspace.tiles))
      if let frame = place.floatingFrame {
        workspace.rememberFloatingFrames([Placement(id: window.id, frame: frame)])
      }
      if place.wasFocused { workspace.setFocus(window.id) }
    }
    rows[location.position][location.index] = workspace
    return true
  }
}

extension LateHandOver.Outcome {
  fileprivate mutating func note(_ windowID: WindowID, originalFrame: CGRect?) {
    restored.append(windowID)
    originalFrames[windowID] = originalFrame
  }
}
