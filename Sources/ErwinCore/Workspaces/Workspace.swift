import CoreGraphics

/// An ordered list of tiled windows, xmonad style: the first window is the master, every window
/// has a clear next and previous (wrapping around), and the layout turns list order into frames.
package struct Workspace: Equatable, Sendable {
  /// Every window of the workspace, in order. A flagged one takes no slot and keeps its place.
  package private(set) var members: [WindowID] = []
  private var flags: [WindowID: MemberFlags] = [:]
  /// Where each floating member was when its workspace last left the screen: where it comes back.
  private var floatingFrames: [WindowID: CGRect] = [:]
  private var departures = Departures()
  /// The members without a flag, in order: what the layout places. Stored, so the layouts and
  /// each frame of a slide read it without work; `refreshWindows()` keeps it in step.
  package private(set) var windows: [WindowID] = []
  /// The windows that had the focus, the last one first. One that takes a slot or gives one up
  /// counts as not used until it has the focus again.
  package private(set) var used: [WindowID] = []
  package var layout: LayoutKind {
    didSet {
      guard layout != oldValue else { return }
      placesWindows = layout.bound.placesWindows
      stepMemory = StepMemory()
      layoutStates = layout.bound.states(beginningWith: windows, states: layoutStates)
      // Frames remembered for the float layout's windows, so a later return to it starts from
      // where the windows are then, not from where they once floated.
      if placesWindows {
        for windowID in members where flags[windowID]?.contains(.floating) != true {
          floatingFrames[windowID] = nil
        }
      }
      refitView()
    }
  }
  /// Whether the layout gives the windows frames; stored, as `isFloating` asks it per member.
  package private(set) var placesWindows: Bool
  package internal(set) var layoutStates: LayoutStates
  /// Where a scrolling layout's view rests. Kept in every layout, so a scrolling layout comes
  /// back to the view it had.
  package internal(set) var view: ViewAnchor<WindowID>?
  /// Ended by every other command, the focus moving included; not saved.
  var stepMemory = StepMemory()

  /// `windows` already have their places in `layoutStates`.
  package init(
    layout: LayoutKind = .tall, layoutStates: LayoutStates = LayoutStates(),
    windows: [WindowID] = []
  ) {
    self.layout = layout
    self.layoutStates = layoutStates
    placesWindows = layout.bound.placesWindows
    members = windows
    self.windows = windows
    refitView()
  }

  package var count: Int { windows.count }

  /// The tiled window that `swap` and the slots are relative to, and where a new window goes.
  package var focused: WindowID? { used.first { flags[$0] == nil } }

  /// The floating window the focus was on, if it was on one after the tiled `focused`.
  package var focusedFloating: WindowID? { used.first.flatMap { flags[$0] == nil ? nil : $0 } }

  /// Whether the window is on this workspace, flagged or not.
  package func holds(_ windowID: WindowID) -> Bool {
    members.contains(windowID)
  }

  package func tiles(_ windowID: WindowID) -> Bool {
    windows.contains(windowID)
  }

  /// Whether the window is seen with this workspace: tiled, or floating while its app isn't
  /// hidden.
  package func shows(_ windowID: WindowID) -> Bool {
    tiles(windowID) || flags[windowID] == .floating
  }

  package func flags(of windowID: WindowID) -> MemberFlags {
    flags[windowID] ?? []
  }

  /// The members whose app is hidden, in order.
  package var hidden: [WindowID] { members(flagged: .hidden) }

  /// The members the user floated, in order, whether their app is hidden or not.
  package var floating: [WindowID] { members(flagged: .floating) }

  /// The window that had the focus last, floating or tiled: the one to focus again when the
  /// workspace comes back on screen.
  package var lastFocused: WindowID? { used.first }

  package func floatingFrame(of windowID: WindowID) -> CGRect? {
    floatingFrames[windowID]
  }

  private func members(flagged flag: MemberFlags) -> [WindowID] {
    flags.isEmpty ? [] : members.filter { flags[$0]?.contains(flag) == true }
  }

  /// The 1-based position in the list; 1 is the master.
  package func slot(of windowID: WindowID) -> Int? {
    windows.firstIndex(of: windowID).map { $0 + 1 }
  }

  // MARK: - Membership

  /// Adds a window right after the focused one, or at the end if nothing is focused.
  @discardableResult
  package mutating func insert(_ windowID: WindowID) -> Bool {
    guard !holds(windowID) else { return false }
    _ = place(windowID, atSlotIndex: insertionIndex)
    refitView()
    return true
  }

  /// Adds a window at the end of the list, whatever has focus.
  @discardableResult
  package mutating func append(_ windowID: WindowID) -> Bool {
    guard !holds(windowID) else { return false }
    _ = place(windowID, atSlotIndex: windows.count)
    refitView()
    return true
  }

  /// Adds a member of `other` at the end of the list, with its flags and where it floats.
  package mutating func append(member windowID: WindowID, of other: Workspace) {
    let memberFlags = other.flags(of: windowID)
    guard !memberFlags.isEmpty else {
      append(windowID)
      return
    }
    insert(windowID, flagged: memberFlags, before: nil)
    floatingFrames[windowID] = other.floatingFrames[windowID]
  }

  /// Adds a window just before `other` (it takes `other`'s place, and `other` moves one later),
  /// or at the end if `other` is `nil` or not in the list.
  @discardableResult
  package mutating func insert(_ windowID: WindowID, before other: WindowID?) -> Bool {
    guard !holds(windowID) else { return false }
    let index = other.flatMap { windows.firstIndex(of: $0) } ?? windows.count
    _ = place(windowID, atSlotIndex: index)
    refitView()
    return true
  }

  /// Removes a window. If it had focus, focus moves to the window that took its place (or the
  /// new last window), and so does the strip's view if it started at that window.
  @discardableResult
  package mutating func remove(_ windowID: WindowID) -> Bool {
    if flags[windowID] != nil {
      // It leaves the layout states from the place it would take, as it kept its state there.
      layoutStates.remove(windowID, from: members.filter { flags[$0] == nil || $0 == windowID })
      flags[windowID] = nil
      floatingFrames[windowID] = nil
      used.removeAll { $0 == windowID }
      members.removeAll { $0 == windowID }
      refreshWindows()
      return true
    }
    guard let index = windows.firstIndex(of: windowID) else { return false }
    let view = view(whenLeaving: index)
    layoutStates.leave(windowID, from: windows)
    layoutStates.remove(windowID, from: windows)
    floatingFrames[windowID] = nil
    members.removeAll { $0 == windowID }
    refreshWindows()
    vacate(windowID, slot: index, view: view)
    return true
  }

  /// As the tab shown in a tab group does: `new` takes `old`'s slot or place in the list, its
  /// flags, where it floats, its layout state and the focus.
  @discardableResult
  package mutating func replace(_ old: WindowID, with new: WindowID) -> Bool {
    guard let position = members.firstIndex(of: old), !holds(new) else { return false }
    members[position] = new
    flags[new] = flags.removeValue(forKey: old)
    floatingFrames[new] = floatingFrames.removeValue(forKey: old)
    layoutStates.replace(old, with: new)
    used = used.map { $0 == old ? new : $0 }
    if view?.window == old { view = view?.map { _ in new } }
    refreshWindows()
    return true
  }

  /// The window stays a member but takes no slot. It keeps its layout state (its strip column, its
  /// place in tall's main section), so it comes back as it was. A floating window can be hidden
  /// too, and floats again when it is shown.
  @discardableResult
  package mutating func hide(_ windowID: WindowID) -> Bool {
    if windows.contains(windowID) { return takeSlot(of: windowID, flag: .hidden) }
    guard flags[windowID] == .floating else { return false }
    flags[windowID]?.insert(.hidden)
    used.removeAll { $0 == windowID }
    return true
  }

  /// A hidden window takes its slot again, in its place in the list, or floats again.
  @discardableResult
  package mutating func show(_ windowID: WindowID) -> Bool {
    clear(.hidden, of: windowID)
  }

  /// The user takes the window out of tiling: it stays a member, in its place, without a slot,
  /// and keeps its layout state as a hidden window does.
  @discardableResult
  package mutating func float(_ windowID: WindowID) -> Bool {
    takeSlot(of: windowID, flag: .floating)
  }

  /// A floating window takes its slot again, in its place in the list.
  @discardableResult
  package mutating func tile(_ windowID: WindowID) -> Bool {
    guard clear(.floating, of: windowID) else { return false }
    floatingFrames[windowID] = nil
    return true
  }

  /// Remembers where the floating members among `placements` are, as their workspace leaves the
  /// screen, so they come back there.
  package mutating func rememberFloatingFrames(_ placements: [Placement]) {
    for placement in placements where isFloating(placement.id) {
      floatingFrames[placement.id] = placement.frame
    }
  }

  /// Adds a flagged window before the member `follower`, or at the end.
  package mutating func insert(
    _ windowID: WindowID, flagged memberFlags: MemberFlags, before follower: WindowID?
  ) {
    guard !holds(windowID), !memberFlags.isEmpty else { return }
    departures.joined(windowID)
    flags[windowID] = memberFlags
    members.insert(windowID, at: follower.flatMap(members.firstIndex) ?? members.count)
  }

  private mutating func takeSlot(of windowID: WindowID, flag: MemberFlags) -> Bool {
    guard let index = windows.firstIndex(of: windowID) else { return false }
    let view = view(whenLeaving: index)
    layoutStates.leave(windowID, from: windows)
    flags[windowID, default: []].insert(flag)
    refreshWindows()
    vacate(windowID, slot: index, view: view)
    return true
  }

  private mutating func clear(_ flag: MemberFlags, of windowID: WindowID) -> Bool {
    guard flags[windowID]?.contains(flag) == true else { return false }
    flags[windowID]?.remove(flag)
    if flags[windowID]?.isEmpty == true { flags[windowID] = nil }
    refreshWindows()
    used.removeAll { $0 == windowID }
    if tiles(windowID) { layoutStates.join(windowID, in: windows) }
    refitView()
    return true
  }

  /// Puts a new member where it takes the slot at `index`, or where the layout moves it to:
  /// right after the tiled window before it, so a flagged member stays before the window it came
  /// before. Returns the slot it took.
  mutating func place(_ windowID: WindowID, atSlotIndex requested: Int) -> Int {
    departures.joined(windowID)
    let index = joiningIndex(of: windowID, at: requested)
    let position = index == 0 ? 0 : (members.firstIndex(of: windows[index - 1]) ?? -1) + 1
    members.insert(windowID, at: position)
    refreshWindows()
    layoutStates.join(windowID, in: windows)
    return index
  }

  private mutating func refreshWindows() {
    windows = flags.isEmpty ? members : members.filter { flags[$0] == nil }
  }

  /// Slot `index` lost its window: focus moves to the window that took it, or the new last one.
  private mutating func vacate(_ id: WindowID, slot index: Int, view: ViewAnchor<WindowID>?) {
    let successor = windows.isEmpty ? nil : windows[min(index, windows.count - 1)]
    if let place = used.firstIndex(of: id) {
      let wasFocused = !used[..<place].contains(where: tiles)
      used.remove(at: place)
      if wasFocused, let successor { use(successor, at: place) }
    }
    self.view = view
    refitView()
  }

  // MARK: - Focus and order

  private mutating func use(_ windowID: WindowID, at place: Int = 0) {
    used.removeAll { $0 == windowID }
    used.insert(windowID, at: min(place, used.count))
  }

  /// The tiled window `windowID` takes the focus from the tiled one that has it. A floating
  /// window used since stays the last one used.
  mutating func passFocus(to windowID: WindowID) {
    use(windowID, at: used.firstIndex(where: tiles) ?? used.count)
    stepMemory = StepMemory()
  }

  /// Records that the operating system focused `windowID`. A floating window becomes
  /// `lastFocused` only, so `focused` stays the tiled window `swap` and the slots go by.
  /// Returns whether anything changed.
  @discardableResult
  package mutating func setFocus(_ windowID: WindowID) -> Bool {
    if shows(windowID) && !tiles(windowID) {
      guard focusedFloating != windowID else { return false }
      use(windowID)
      return true
    }
    guard tiles(windowID) else { return false }
    let leftFloating = focusedFloating != nil
    let wasFocused = focused == windowID
    use(windowID)
    guard !wasFocused else { return leftFloating }
    stepMemory = StepMemory()
    refitView()
    return true
  }
}

/// Reordering the list. Here rather than in `Workspace+Order.swift`, so `members` can stay
/// private to `Workspace`.
extension Workspace {
  /// The two windows trade places in the list; flagged members stay where they are.
  /// The view keeps its place: the windows move through it, as through every other slot.
  mutating func swapSlots(_ first: Int, _ second: Int) {
    let anchor = view?.flatMap { windows.firstIndex(of: $0) }
    layoutStates.swap(windows[first], windows[second])
    if let firstPosition = members.firstIndex(of: windows[first]),
      let secondPosition = members.firstIndex(of: windows[second])
    {
      members.swapAt(firstPosition, secondPosition)
    }
    refreshWindows()
    if let anchor { view = anchor.map { windows[$0] } }
    refitView()
  }

  /// Puts the tiled windows in `order`, a reordering of `windows`; flagged members keep their
  /// places, and the layouts' states go with the slots, as in `swapSlots`.
  mutating func reorderWindows(_ order: [WindowID]) {
    var traded = windows
    for (slot, windowID) in order.enumerated() where traded[slot] != windowID {
      guard let other = traded.firstIndex(of: windowID) else { continue }
      layoutStates.swap(traded[slot], windowID)
      traded.swapAt(slot, other)
    }
    let slots = members.indices.filter { flags[members[$0]] == nil }
    for (position, windowID) in zip(slots, order) { members[position] = windowID }
    refreshWindows()
  }
}

/// Windows sent away and moved back. Here rather than in a file of its own, so `departures` can
/// stay private to `Workspace`.
extension Workspace {
  /// Adds a window that comes back: to the place it was sent away from, if it was sent from
  /// here, and into `tall`'s master section if it left it; else as `insert` does.
  @discardableResult
  package mutating func insertReturning(_ windowID: WindowID) -> Bool {
    guard !holds(windowID) else { return false }
    guard let returning = departures.returnPlace(of: windowID, among: windows) else {
      return insert(windowID)
    }
    let count = count
    _ = place(windowID, atSlotIndex: returning.index)
    if returning.isInMainSection {
      update(\.tall) { state, _ in state.growMainSection(of: count) }
    }
    refitView()
    return true
  }

  /// Removes a window sent to another workspace; a tiled one leaves its place behind, to come
  /// back to (`insertReturning`). Leaving `tall`'s master section shrinks it whatever the layout
  /// (`TallLayoutState.remove`), so the return grows it back whatever the layout.
  @discardableResult
  package mutating func sendAway(_ windowID: WindowID) -> Bool {
    if let index = windows.firstIndex(of: windowID) {
      departures.leave(
        windowID, from: windows,
        isInMainSection: index < layoutStates.tall.mainCount(for: windows.count))
    }
    return remove(windowID)
  }

  package mutating func forgetDeparture(of windowID: WindowID) {
    departures.forget(windowID)
  }

  package mutating func replaceInDepartures(_ old: WindowID, with new: WindowID) {
    departures.replace(old, with: new)
  }
}
