import ApplicationServices
import ErwinCore

/// The windows `MacWindowSystem` tracks: each one's element, its app, and how it was last read, so a
/// move or resize can be reported after reading less of it.
struct TrackedWindows {
  private struct Entry {
    let element: AXUIElement
    let processID: pid_t
    var lastRead: WindowInfo?
    /// Whether its app didn't list it at the last read of the app's windows.
    var isUnlisted = false
    /// Where erwind last set its frame and read it back: a tile, or a resize the user made with
    /// the modifier. No move of the app's, and no step of a slide, changes it.
    var placedFrame: CGRect?
  }

  private var entries: [WindowID: Entry] = [:]
  /// Whether their app is hidden, which no window says of itself: every read takes it from here.
  private(set) var isHidden = false

  var ids: [WindowID] { entries.keys.sorted() }

  func contains(_ windowID: WindowID) -> Bool { entries[windowID] != nil }
  func element(of windowID: WindowID) -> AXUIElement? { entries[windowID]?.element }
  func processID(of windowID: WindowID) -> pid_t? { entries[windowID]?.processID }
  func lastRead(of windowID: WindowID) -> WindowInfo? { entries[windowID]?.lastRead }
  func placedFrame(of windowID: WindowID) -> CGRect? { entries[windowID]?.placedFrame }
  var hasUnlisted: Bool { entries.values.contains(where: \.isUnlisted) }

  func ids(ownedBy processID: pid_t) -> [WindowID] {
    entries.filter { $0.value.processID == processID }.map(\.key)
  }

  /// The window `element` stands for, found by identity: for an element that can't be asked for
  /// its id any more (destroyed).
  func identify(_ element: AXUIElement) -> WindowID? {
    entries.first { CFEqual($0.value.element, element) }?.key
  }

  mutating func track(_ element: AXUIElement, as windowID: WindowID, ownedBy processID: pid_t) {
    entries[windowID] = Entry(element: element, processID: processID)
  }

  /// Whether the window was tracked.
  mutating func forget(_ windowID: WindowID) -> Bool {
    entries.removeValue(forKey: windowID) != nil
  }

  mutating func forgetAll() {
    entries = [:]
  }

  /// Reads the window in full, keeping the result as its last read.
  @MainActor
  mutating func read(_ id: WindowID, by reader: WindowReader) -> WindowInfo? {
    guard let entry = entries[id],
      var info = reader.read(
        entry.element, id: id, processID: entry.processID, known: entry.lastRead)
    else { return nil }
    info.isHidden = isHidden
    info.isUnlisted = entry.isUnlisted
    entries[id]?.lastRead = info
    return info
  }

  /// The app hidden or shown: the last reads that change with it, kept as the last reads.
  mutating func setHidden(_ isHidden: Bool) -> [WindowInfo] {
    guard isHidden != self.isHidden else { return [] }
    self.isHidden = isHidden
    return ids.compactMap { windowID in
      entries[windowID]?.lastRead?.isHidden = isHidden
      return entries[windowID]?.lastRead
    }
  }

  /// Marks each of `ids` as listed by its app or not, as a read of the app's windows found;
  /// returns the last reads that changed.
  mutating func noteListed(_ listed: Set<WindowID>, among ids: [WindowID]) -> [WindowInfo] {
    ids.compactMap { windowID in
      let isUnlisted = !listed.contains(windowID)
      guard var entry = entries[windowID], entry.isUnlisted != isUnlisted else { return nil }
      entry.isUnlisted = isUnlisted
      entry.lastRead?.isUnlisted = isUnlisted
      entries[windowID] = entry
      return entry.lastRead
    }
  }

  /// erwind placed the window, and read it back in `frame`: kept as where it was placed, and as
  /// the last read.
  mutating func notePlaced(_ frame: CGRect, of windowID: WindowID) -> WindowInfo? {
    entries[windowID]?.placedFrame = frame
    return note(frame, of: windowID)
  }

  /// The last read with a new frame (and full screen state), kept as the last read.
  mutating func note(
    _ frame: CGRect, isFullscreen: Bool? = nil, of windowID: WindowID
  ) -> WindowInfo? {
    guard var info = entries[windowID]?.lastRead else { return nil }
    info.frame = frame
    if let isFullscreen { info.isFullscreen = isFullscreen }
    entries[windowID]?.lastRead = info
    return info
  }
}
