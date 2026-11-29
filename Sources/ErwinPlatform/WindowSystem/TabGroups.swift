import CoreGraphics
import ErwinCore

/// One app's native tab groups as the window system sees them: which tracked windows are hidden
/// tabs, and what a burst of notifications did to them. Only the selected tab of a group is
/// listed in `AXWindows`; hiding a tab destroys nothing, and a window on another Space leaves the
/// list just the same, so tab counts and frames tell them apart (`macos-behaviour.md`, Native
/// tabs; `delays-and-heuristics.md`, Tab groups).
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

  /// What `AXWindows` lists, with the tab count (1 without a tab group) and frame of the windows
  /// `windowsToRead` names.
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

  /// The windows tracked, with the frame each was last read at.
  struct Tracked {
    var ids: Set<WindowID>
    var frames: [WindowID: CGRect]
  }

  private struct Burst {
    var previousMain: WindowID?
    var newMain: WindowID?
    var created: [WindowID] = []
    /// Shown windows destroyed, and where each was last read.
    var destroyed: [WindowID] = []
    var destroyedFrames: [WindowID: CGRect] = [:]
    /// A hidden tab closed: its group's count is out of date.
    var isHiddenClosed = false
  }

  private(set) var hidden: Set<WindowID> = []
  private var main: WindowID?
  private var listed: Set<WindowID>
  /// The tab counts last read, against which a merge's gain is counted.
  private var tabCounts: [WindowID: Int]
  /// A group lost a tab without its count being read: a hidden tab closed.
  private var areCountsStale = false
  /// Windows taken out of hiding whose report failed, to be reported at the next settle.
  private var unreported: Set<WindowID> = []
  private var burst: Burst?

  init(listing: Listing = Listing(), main: WindowID? = nil) {
    listed = listing.windows
    tabCounts = listing.tabCounts
    self.main = main
  }

  func isHidden(_ windowID: WindowID) -> Bool { hidden.contains(windowID) }

  var isSettling: Bool { burst != nil }

  /// Whether the burst open changed the app's main window.
  var hasNewMain: Bool { burst?.newMain != nil }

  /// The windows whose frame a settle needs, given what is listed now: those that may be a tab
  /// shown in another's place (the new main window, hidden tabs listed again, windows first seen).
  func framesToRead(listed now: Set<WindowID>) -> Set<WindowID> {
    guard let burst else { return [] }
    var windows = hidden.union(burst.created).intersection(now)
    if let new = burst.newMain, now.contains(new) { windows.insert(new) }
    return windows
  }

  /// `windowID` is the new main window, in the burst open or in one it opens.
  mutating func mainChanged(to windowID: WindowID) {
    _ = open()
    burst?.newMain = windowID
  }

  /// Whether a window seen for the first time waits for the burst to settle: it may be a tab
  /// taking another's place, however it was seen first (Finder reports a new tab's focus before
  /// it becomes main, Ghostty its main window change before its creation).
  mutating func holds(firstSeen windowID: WindowID) -> Bool {
    guard burst != nil else { return false }
    burst?.created.append(windowID)
    return true
  }

  /// Opens a burst without a change of main window, to look for merged windows. Returns whether
  /// one opened.
  mutating func open() -> Bool {
    guard burst == nil else { return false }
    burst = Burst(previousMain: main)
    return true
  }

  /// Whether the window is held by the burst, first seen in it.
  func holds(created windowID: WindowID) -> Bool {
    burst?.created.contains(windowID) == true
  }

  /// Whether a destroyed window goes unreported for now: it may be the shown tab closing, which
  /// the next tab replaces, during a burst or in an app with hidden tabs (where a burst opens, as
  /// closing the shown tab of a window not in front changes no main window); a hidden tab is never
  /// reported. `frame` is where it was last read.
  mutating func holds(destroyed windowID: WindowID, frame: CGRect?) -> Bool {
    if hidden.remove(windowID) != nil {
      if burst == nil { areCountsStale = true }
      burst?.isHiddenClosed = true
      return true
    }
    guard burst != nil || !hidden.isEmpty else { return false }
    _ = open()
    burst?.destroyed.append(windowID)
    burst?.destroyedFrames[windowID] = frame
    return true
  }

  /// Ends the burst without reading the app, which quit: the windows it held that erwind had
  /// reported are gone.
  mutating func abandon() -> [Change] {
    guard let burst else { return [] }
    self.burst = nil
    return burst.destroyed.filter { !burst.created.contains($0) }.map(Change.destroyed)
  }

  /// The window settled as shown couldn't be read, so it wasn't reported: it is, at the next
  /// settle that lists it.
  mutating func reportFailed(_ windowID: WindowID) {
    unreported.insert(windowID)
  }

  /// The windows whose tab count `settle` needs: the new main window, the windows listed for the
  /// first time (a count left unread would later look like a gain), and the windows listed both
  /// times if any left the list or a count may be out of date. Every other read is saved, as each
  /// is a round trip to the app on the main thread.
  func windowsToRead(listed now: Set<WindowID>) -> Set<WindowID> {
    guard let burst else { return [] }
    var windows = now.subtracting(listed)
    if let new = burst.newMain, now.contains(new) { windows.insert(new) }
    if areCountsStale || !listed.subtracting(now).isEmpty || !hidden.isDisjoint(with: now) {
      windows.formUnion(listed.intersection(now))
    }
    return windows
  }

  /// What the burst did, given what is listed now and the windows still tracked.
  mutating func settle(_ now: Listing, tracked: Tracked) -> [Change] {
    guard var burst else { return [] }
    self.burst = nil
    // Opened and closed within the burst: never reported, and gone.
    let fleeting = Set(burst.created).intersection(burst.destroyed)
    burst.created.removeAll(where: fleeting.contains)
    burst.destroyed.removeAll(where: fleeting.contains)
    var changes = replacements(in: burst, now: now, tracked: tracked)
    for case .replaced(let old, let new) in changes {
      burst.created.removeAll { $0 == new }
      burst.destroyed.removeAll { $0 == old }
    }
    let listedAgain = hidden.intersection(now.windows).union(unreported.intersection(now.windows))
    for windowID in listedAgain.sorted() where !burst.created.contains(windowID) {
      hidden.remove(windowID)
      changes.append(.created(windowID))
    }
    unreported.subtract(now.windows)
    changes += burst.created.map(Change.created)
    changes += burst.destroyed.map(Change.destroyed)
    changes += merged(now: now, tracked: tracked, burst: burst)
    listed = now.windows
    tabCounts = tabCounts.merging(now.tabCounts) { _, read in read }.filter {
      listed.contains($0.key)
    }
    areCountsStale = burst.isHiddenClosed
    main = burst.newMain ?? main
    return changes
  }

  /// The windows that left the list, or closed, and the tabs shown in their place. A tab shown is
  /// the new main window or a hidden tab listed again; it replaces the previous main window if
  /// that left, and otherwise a window that left or closed where the tab opens (a tab selected in
  /// a window that wasn't main, or the shown tab of one closed). A window first seen counts only
  /// if it shows a tab group (a new tab, or a tab of a group open since before erwind started),
  /// or shows none as the last tab left when the shown one closed. A window already reported never
  /// takes over, so a Space switch to one replaces nothing.
  private mutating func replacements(in burst: Burst, now: Listing, tracked: Tracked) -> [Change] {
    let shown = ([burst.newMain].compactMap { $0 } + hidden.intersection(now.windows).sorted())
      .filter { now.windows.contains($0) && (hidden.contains($0) || burst.created.contains($0)) }
    var gone = listed.subtracting(now.windows).subtracting(hidden).intersection(tracked.ids)
      .union(burst.destroyed)
    var changes: [Change] = []
    for new in Self.unique(shown) {
      guard let old = takingPlace(of: new, among: gone, in: burst, now: now, tracked: tracked)
      else { continue }
      gone.remove(old)
      hidden.remove(new)
      if !burst.destroyed.contains(old) { hidden.insert(old) }
      changes.append(.replaced(old, with: new))
    }
    return changes
  }

  /// The window among `gone` whose place `new` takes, if any.
  private func takingPlace(
    of new: WindowID, among gone: Set<WindowID>, in burst: Burst, now: Listing, tracked: Tracked
  ) -> WindowID? {
    let frame = { (old: WindowID) in burst.destroyedFrames[old] ?? tracked.frames[old] }
    let opensOver = { (old: WindowID) in
      now.frames[new].map { new in frame(old).map { Self.opens(new, over: $0) } == true } == true
    }
    let isTab = { (old: WindowID) in
      hidden.contains(new)
        || (now.tabCount(of: new) > 1 || burst.destroyed.contains(old)) && opensOver(old)
    }
    if let previous = burst.previousMain, previous != new, gone.contains(previous),
      new == burst.newMain, hidden.contains(new) || isTab(previous)
    {
      return previous
    }
    return gone.sorted().first { $0 != new && isTab($0) && opensOver($0) }
  }

  private static func unique(_ windows: [WindowID]) -> [WindowID] {
    var seen: Set<WindowID> = []
    return windows.filter { seen.insert($0).inserted }
  }

  /// Whether a new tab in `frame` opened over a window at `other`: at its left edge and with its
  /// width, its top at the window's or up to a tab bar above it. As its tab bar appears, Finder
  /// makes a short window taller; Terminal makes it taller and fits it on the display, moving its
  /// top up (`macos-behaviour.md`, Native tabs).
  private static func opens(_ frame: CGRect, over other: CGRect) -> Bool {
    let rise = other.minY - frame.minY
    return abs(frame.minX - other.minX) <= 1 && abs(frame.width - other.width) <= 1
      && (-1...tabBarHeight).contains(rise)
  }

  /// The tallest native tab bar: 28 points measured, with room for one taller.
  private static let tabBarHeight: CGFloat = 50

  /// Windows listed at the last settle that left the list without closing, while windows listed
  /// both times gained at least as many tabs: they joined those tab groups.
  private mutating func merged(now: Listing, tracked: Tracked, burst: Burst) -> [Change] {
    let left = listed.subtracting(now.windows).subtracting(hidden)
      .subtracting(burst.destroyed).intersection(tracked.ids)
    guard !left.isEmpty else { return [] }
    let gained = listed.intersection(now.windows).reduce(0) { total, windowID in
      total + max(0, now.tabCount(of: windowID) - (tabCounts[windowID] ?? 1))
    }
    guard gained >= left.count else { return [] }
    hidden.formUnion(left)
    return left.sorted().map(Change.tabbed)
  }
}
