import CoreGraphics
import ErwinCore

/// One app's native tab groups as the window system sees them: which tracked windows are hidden
/// tabs, and what changed between two reads of the app. Only the selected tab of a group is
/// listed in `AXWindows`; hiding a tab destroys nothing, and a window on another Space leaves the
/// list just the same, so tab counts and frames tell them apart (`macos-behaviour.md`, Native
/// tabs; `delays-and-heuristics.md`, Tab groups).
///
/// A notification that may concern tabs opens a burst, which holds the windows created and
/// destroyed meanwhile until it is settled, once the notifications already waiting are in. What
/// a settle concludes depends only on what the app lists then and what was tracked and destroyed
/// before, never on which notifications came or in which order: an app may send a burst's
/// notifications apart, and a settle may fall anywhere between them (#153).
struct TabGroups {
  enum Change: Equatable {
    /// `new` is shown where `old` was and takes its place; `old` is a hidden tab, gone, or (when
    /// a `created` of it follows) a tab moved out to a window of its own.
    case replaced(WindowID, with: WindowID)
    /// A window to report as new: one created in the burst, a hidden tab listed again on its
    /// own, or the tab moved out of a group that kept its place.
    case created(WindowID)
    case destroyed(WindowID)
    /// A listed window joined another's tab group (Merge All Windows).
    case tabbed(WindowID)
  }

  /// What `AXWindows` lists, with the tab count (1 without a tab group) and frame of the windows
  /// `windowsToRead` and `framesToRead` name.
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

  /// The windows tracked, with the frame each was last read at and the one erwind last placed it
  /// at.
  struct Tracked {
    var ids: Set<WindowID>
    var frames: [WindowID: CGRect]
    var placed: [WindowID: CGRect] = [:]
  }

  private struct Burst {
    /// Read only to report the focus afterwards, never to decide what the burst did.
    var newMain: WindowID?
    /// The windows that became main or had the focus in the burst.
    var inFront: Set<WindowID> = []
    var created: [WindowID] = []
    /// Shown windows destroyed, and where each was last read.
    var destroyed: [WindowID] = []
    var destroyedFrames: [WindowID: CGRect] = [:]
    /// A hidden tab closed: its group's count is out of date.
    var isHiddenClosed = false
  }

  /// The tabs shown in other windows' places, the windows whose places they took, and the changes
  /// that say so.
  private struct Placed {
    var changes: [Change] = []
    var shown: Set<WindowID> = []
    var replaced: Set<WindowID> = []
  }

  private(set) var hidden: Set<WindowID> = []
  private var listed: Set<WindowID>
  /// The tab counts last read, against which a merge's gain is counted.
  private var tabCounts: [WindowID: Int]
  /// A group lost a tab without its count being read: a hidden tab closed.
  private var areCountsStale = false
  /// Windows taken out of hiding whose report failed, to be reported at the next settle.
  private var unreported: Set<WindowID> = []
  private var burst: Burst?

  init(listing: Listing = Listing()) {
    listed = listing.windows
    tabCounts = listing.tabCounts
  }

  func isHidden(_ windowID: WindowID) -> Bool { hidden.contains(windowID) }

  var isSettling: Bool { burst != nil }

  /// Whether the burst open changed the app's main window, after which the focus is read.
  var hasNewMain: Bool { burst?.newMain != nil }

  /// Whether the app has a tab group, as far as known: hidden tabs, or a listed window with tabs
  /// (a group open since before erwind started, whose hidden tabs it has never seen).
  var hasGroups: Bool { !hidden.isEmpty || tabCounts.values.contains { $0 > 1 } }

  /// The windows whose frame a settle needs, given what is listed now: those that may be a tab
  /// shown in another's place (hidden tabs listed again, windows first seen), and, when one of
  /// those is listed, the windows listed both times with a tab group, which may have had a tab
  /// moved out (Move Tab to New Window).
  func framesToRead(listed now: Set<WindowID>) -> Set<WindowID> {
    guard let burst else { return [] }
    let candidates = Self.candidates(hidden: hidden, created: burst.created, listed: now)
    guard !candidates.isEmpty else { return [] }
    let groups = listed.intersection(now).subtracting(hidden).filter { tabCounts[$0] ?? 1 > 1 }
    return Set(candidates).union(groups)
  }

  /// Whether the burst holds a window first seen, and still open, that became main or had the
  /// focus in it and that `now` doesn't list.
  func isMissingAWindowInFront(listed now: Set<WindowID>) -> Bool {
    guard let burst else { return false }
    return burst.inFront.contains {
      burst.created.contains($0) && !now.contains($0) && !burst.destroyed.contains($0)
    }
  }

  /// `windowID` has the focus, in the burst open.
  mutating func focused(_ windowID: WindowID) {
    burst?.inFront.insert(windowID)
  }

  /// `windowID` is the new main window, in the burst open or in one it opens.
  mutating func mainChanged(to windowID: WindowID) {
    _ = open()
    burst?.newMain = windowID
    burst?.inFront.insert(windowID)
  }

  /// Whether a window seen for the first time waits for the burst to settle: it may be a tab
  /// taking another's place.
  mutating func holds(firstSeen windowID: WindowID) -> Bool {
    guard burst != nil else { return false }
    burst?.created.append(windowID)
    return true
  }

  /// Opens a burst. Returns whether one opened.
  mutating func open() -> Bool {
    guard burst == nil else { return false }
    burst = Burst()
    return true
  }

  /// Whether the window is held by the burst, first seen in it.
  func holds(created windowID: WindowID) -> Bool {
    burst?.created.contains(windowID) == true
  }

  /// Whether a destroyed window goes unreported for now: it may be the shown tab closing, which
  /// the next tab replaces, during a burst or in an app with a tab group (where a burst opens, as
  /// closing the shown tab of a window not in front changes no main window); a hidden tab is never
  /// reported. `frame` is where it was last read.
  mutating func holds(destroyed windowID: WindowID, frame: CGRect?) -> Bool {
    if hidden.remove(windowID) != nil {
      if burst == nil { areCountsStale = true }
      burst?.isHiddenClosed = true
      return true
    }
    guard burst != nil || hasGroups else { return false }
    _ = open()
    burst?.destroyed.append(windowID)
    burst?.destroyedFrames[windowID] = frame
    return true
  }

  /// Ends the burst without a read of the app, which didn't answer: what it held is reported as it
  /// is, and the last read stays the one to compare the next with.
  mutating func giveUp() -> [Change] {
    guard let burst else { return [] }
    self.burst = nil
    if burst.isHiddenClosed { areCountsStale = true }
    let fleeting = Set(burst.created).intersection(burst.destroyed)
    return burst.created.filter { !fleeting.contains($0) }.map(Change.created)
      + burst.destroyed.filter { !fleeting.contains($0) }.map(Change.destroyed)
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

  /// The windows whose tab count `settle` needs: the windows listed for the first time (a count
  /// left unread would later look like a gain), and the windows listed both times if any left the
  /// list, one may have been moved out of a group, or a count may be out of date. Every other read
  /// is saved, as each is a round trip to the app on the main thread.
  func windowsToRead(listed now: Set<WindowID>) -> Set<WindowID> {
    guard burst != nil else { return [] }
    var windows = now.subtracting(listed)
    let mayHaveLeftAGroup = hasGroups && !windows.isEmpty
    if areCountsStale || mayHaveLeftAGroup || !listed.subtracting(now).isEmpty
      || !hidden.isDisjoint(with: now)
    {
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
    let placed = replacements(in: burst, now: now, tracked: tracked)
    var changes = placed.changes
    burst.created.removeAll(where: placed.shown.contains)
    burst.destroyed.removeAll(where: placed.replaced.contains)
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
    return changes
  }

  /// What may be shown in another's place: hidden tabs listed again, then windows first seen in
  /// the burst. A window already reported never takes over, so a Space switch to one replaces
  /// nothing.
  private static func candidates(
    hidden: Set<WindowID>, created: [WindowID], listed now: Set<WindowID>
  ) -> [WindowID] {
    unique(hidden.intersection(now).sorted() + created.filter(now.contains))
  }

  /// The tabs shown in the place of windows that left the list or closed since the last read; then
  /// in the place of windows still listed but moved away (a tab moved out); then in the place of
  /// windows that left before. Those last count as a read may have come up short, and mustn't hide
  /// a window that left before it, but a window away longer (on another Space) is only a guess.
  private mutating func replacements(in burst: Burst, now: Listing, tracked: Tracked) -> Placed {
    let candidates = Self.candidates(hidden: hidden, created: burst.created, listed: now.windows)
    let justLeft = listed.subtracting(now.windows).intersection(tracked.ids)
      .union(burst.destroyed).subtracting(hidden)
    let awayLonger = tracked.ids.subtracting(now.windows).subtracting(burst.created)
      .subtracting(hidden).subtracting(justLeft)
    var placed = Placed()
    func takePlaces(among gone: [WindowID]) {
      var gone = gone
      for new in candidates where !placed.shown.contains(new) {
        guard let old = takingPlace(of: new, among: gone, in: burst, now: now, tracked: tracked)
        else { continue }
        gone.removeAll { $0 == old }
        hidden.remove(new)
        if !burst.destroyed.contains(old) { hidden.insert(old) }
        placed.changes.append(.replaced(old, with: new))
        placed.shown.insert(new)
        placed.replaced.insert(old)
      }
    }
    takePlaces(among: justLeft.sorted())
    var stayed = listed.intersection(now.windows).subtracting(hidden).intersection(tracked.ids)
    for new in candidates where !placed.shown.contains(new) {
      guard let old = movedOut(by: new, among: stayed, now: now, tracked: tracked) else { continue }
      stayed.remove(old)
      hidden.remove(new)
      placed.changes += [.replaced(old, with: new), .created(old)]
      placed.shown.insert(new)
    }
    takePlaces(among: awayLonger.sorted())
    return placed
  }

  /// The window among `gone` whose place `new` takes, if any: one it opens over. A hidden tab
  /// always may, a window first seen only if it shows a tab group (a new tab, or a tab of a group
  /// open since before erwind started), or is the last tab left as the shown one closed: then the
  /// closed one was destroyed in the burst, or showed a tab group and has the very frame, its close
  /// still to come (#157); a window leaving full screen leaves a window of its frame behind too.
  /// A hidden tab takes the place of the one window that left since the last read if none is
  /// where it opens.
  private func takingPlace(
    of new: WindowID, among gone: [WindowID], in burst: Burst, now: Listing, tracked: Tracked
  ) -> WindowID? {
    let frame = { (old: WindowID) in burst.destroyedFrames[old] ?? tracked.frames[old] }
    let newFrame = now.frames[new]
    let opensOver = { (old: WindowID) in
      newFrame.map { new in frame(old).map { Self.opens(new, over: $0) } == true } == true
    }
    let isTab = { (old: WindowID) in
      self.hidden.contains(new) || now.tabCount(of: new) > 1 || burst.destroyed.contains(old)
        || self.tabCounts[old] ?? 1 > 1
          && newFrame.map { new in frame(old).map { Self.isSame(new, $0) } == true } == true
    }
    if let old = gone.first(where: { $0 != new && isTab($0) && opensOver($0) }) { return old }
    let left = gone.filter { listed.contains($0) || burst.destroyed.contains($0) }
    guard hidden.contains(new), left.count == 1 else { return nil }
    return left.first
  }

  /// The window among `stayed`, listed both times, that `new` was moved out of: `new` is where it
  /// was, and it has left that place (Move Tab to New Window moves the shown tab out, and the
  /// group shows its next tab where the moved one was). It lost tabs, as the moved tab is alone
  /// in its window now; a window that didn't may just not have been read back since erwind moved
  /// it. Where it was is where erwind last placed it, as the moved tab's own move may have been
  /// read already, or where it was last read, for a window erwind hasn't placed.
  private func movedOut(
    by new: WindowID, among stayed: Set<WindowID>, now: Listing, tracked: Tracked
  ) -> WindowID? {
    guard let newFrame = now.frames[new] else { return nil }
    return stayed.sorted().first { old in
      guard old != new, now.tabCount(of: old) < tabCounts[old] ?? 1, let isNow = now.frames[old]
      else { return false }
      return [tracked.placed[old], tracked.frames[old]].contains { was in
        was.map { Self.opens(newFrame, over: $0) && !Self.opens(isNow, over: $0) } == true
      }
    }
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

  /// Whether two frames are the same, to a point.
  private static func isSame(_ frame: CGRect, _ other: CGRect) -> Bool {
    abs(frame.minX - other.minX) <= 1 && abs(frame.minY - other.minY) <= 1
      && abs(frame.width - other.width) <= 1 && abs(frame.height - other.height) <= 1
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
