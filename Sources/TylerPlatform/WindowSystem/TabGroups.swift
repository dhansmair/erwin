import CoreGraphics
import TylerCore

/// One app's native tab groups as the window system sees them: which tracked windows are hidden
/// tabs, and what a burst of notifications did to them. Only the selected tab of a group is
/// listed in `AXWindows`; hiding a tab destroys nothing, and a window on another Space leaves the
/// list just the same, so tab counts tell them apart (`macos-behaviour.md`, Native tabs).
///
/// A burst opens with a change of main window, a focus or the app coming to the front, holds the
/// windows created and destroyed meanwhile, and is settled once its notifications are in: closing
/// the shown tab sends the next tab's main window change before the closing tab's destroy, and a
/// new tab its main window change before its creation.
struct TabGroups {
  enum Change: Equatable {
    /// `new` is shown where `old` was and takes its place; `old` is a hidden tab or gone.
    case replaced(WindowID, with: WindowID)
    /// A window to report as new: one created in the burst, or a hidden tab listed again on its
    /// own (Move Tab to New Window).
    case created(WindowID)
    case destroyed(WindowID)
    /// A listed window joined another's tab group (Merge All Windows).
    case tabbed(WindowID)
  }

  /// What `AXWindows` lists, with each window's number of tabs (1 without a tab group) and frame.
  struct Listing: Equatable {
    var windows: Set<WindowID>
    var tabCounts: [WindowID: Int]
    var frames: [WindowID: CGRect]

    init(
      windows: Set<WindowID> = [], tabCounts: [WindowID: Int] = [:],
      frames: [WindowID: CGRect] = [:]
    ) {
      self.windows = windows
      self.tabCounts = tabCounts
      self.frames = frames
    }

    func tabCount(of windowID: WindowID) -> Int { tabCounts[windowID] ?? 1 }
  }

  private struct Burst {
    var previousMain: WindowID?
    var newMain: WindowID?
    var created: [WindowID] = []
    var destroyed: [WindowID] = []
  }

  private(set) var hidden: Set<WindowID> = []
  private var main: WindowID?
  private var listing: Listing
  private var burst: Burst?

  init(listing: Listing = Listing(), main: WindowID? = nil) {
    self.listing = listing
    self.main = main
  }

  func isHidden(_ windowID: WindowID) -> Bool { hidden.contains(windowID) }

  /// Opens a burst, or carries on the open one, with `windowID` the new main window. Returns
  /// whether a burst opened, to be settled once its notifications are in.
  mutating func mainChanged(to windowID: WindowID) -> Bool {
    let opened = open()
    burst?.newMain = windowID
    return opened
  }

  /// Opens a burst without a change of main window, to look for merged windows. Returns whether
  /// one opened.
  mutating func open() -> Bool {
    guard burst == nil else { return false }
    burst = Burst(previousMain: main)
    return true
  }

  /// Whether the window created waits for the burst to settle: it is the new main window, which
  /// may be a new tab.
  mutating func holds(created windowID: WindowID) -> Bool {
    guard burst?.newMain == windowID else { return false }
    burst?.created.append(windowID)
    return true
  }

  /// Whether a destroyed window goes unreported for now: during a burst it may be the shown tab
  /// closing, which the next tab replaces; a hidden tab is never reported.
  mutating func holds(destroyed windowID: WindowID) -> Bool {
    if burst != nil {
      burst?.destroyed.append(windowID)
      return true
    }
    return hidden.remove(windowID) != nil
  }

  /// What the burst did, given what is listed now and which windows are still tracked.
  mutating func settle(_ now: Listing, tracked: Set<WindowID>) -> [Change] {
    guard var burst else { return [] }
    self.burst = nil
    var changes: [Change] = []
    if let change = replacement(in: burst, now: now, tracked: tracked) {
      changes.append(change)
      if case .replaced(let old, let new) = change {
        burst.created.removeAll { $0 == new }
        burst.destroyed.removeAll { $0 == old }
      }
    }
    for windowID in hidden.intersection(now.windows).sorted() {
      hidden.remove(windowID)
      changes.append(.created(windowID))
    }
    changes += burst.created.map(Change.created)
    for windowID in burst.destroyed where hidden.remove(windowID) == nil {
      changes.append(.destroyed(windowID))
    }
    changes += merged(now: now, tracked: tracked, burst: burst)
    listing = now
    main = burst.newMain ?? main
    return changes
  }

  /// The window that left the list, or closed, and the one shown in its place: a hidden tab, or
  /// a window first seen in this burst with one tab more than the one it replaces, in its frame (a
  /// new tab). A window already reported is never a tab taking over, nor one with a frame of its
  /// own, so a Space switch replaces nothing.
  private mutating func replacement(in burst: Burst, now: Listing, tracked: Set<WindowID>)
    -> Change?
  {
    guard let old = burst.previousMain, let new = burst.newMain, old != new,
      now.windows.contains(new),
      !hidden.contains(old)
    else { return nil }
    let isClosed = burst.destroyed.contains(old)
    guard isClosed || (tracked.contains(old) && !now.windows.contains(old)) else { return nil }
    let isNewTab =
      burst.created.contains(new) && now.tabCount(of: new) == listing.tabCount(of: old) + 1
      && now.frames[new] != nil && now.frames[new] == listing.frames[old]
    guard hidden.contains(new) || isNewTab else { return nil }
    hidden.remove(new)
    if !isClosed { hidden.insert(old) }
    return .replaced(old, with: new)
  }

  /// Windows listed at the last settle that left the list without closing, while windows listed
  /// both times gained at least as many tabs: they joined those tab groups.
  private mutating func merged(now: Listing, tracked: Set<WindowID>, burst: Burst) -> [Change] {
    let left = listing.windows.subtracting(now.windows).subtracting(hidden)
      .subtracting(burst.destroyed).intersection(tracked)
    guard !left.isEmpty else { return [] }
    let gained = listing.windows.intersection(now.windows).reduce(0) { total, windowID in
      total + max(0, now.tabCount(of: windowID) - listing.tabCount(of: windowID))
    }
    guard gained >= left.count else { return [] }
    hidden.formUnion(left)
    return left.sorted().map(Change.tabbed)
  }
}
