/// The windows sent away from a workspace, and where each was, so a window moved back takes the
/// place it left. It is as if each left a placeholder in the list: `order` is the list as it was
/// when a window last left or came back, placeholders included. The windows there now are taken
/// in their order now, with the placeholders between them after the window each came after, so
/// what changed meanwhile (windows joining, swaps, a layout change) needs no bookkeeping.
/// Remembering neighbours instead went wrong once two windows were away at once.
package struct Departures: Equatable, Sendable {
  private var order: [WindowID] = []
  private var away: Set<WindowID> = []
  /// The windows away that left `tall`'s master section, which shrank by one as they left.
  private var leftMainSection: Set<WindowID> = []

  package init() {}

  /// `windowID` leaves `windows`, the tiled windows in order, itself still among them.
  package mutating func leave(
    _ windowID: WindowID, from windows: [WindowID], isInMainSection: Bool
  ) {
    order = merged(with: windows)
    away.insert(windowID)
    if isInMainSection { leftMainSection.insert(windowID) }
  }

  /// Where `windowID` goes among `windows` if it comes back (`nil` if it never left from here),
  /// and its placeholder is used up. `isInMainSection` says it left `tall`'s master section.
  package mutating func returnPlace(of windowID: WindowID, among windows: [WindowID]) -> ListPlace?
  {
    guard away.contains(windowID), !windows.contains(windowID) else { return nil }
    let full = merged(with: windows)
    guard let position = full.firstIndex(of: windowID) else { return nil }
    let present = Set(windows)
    let isInMainSection = leftMainSection.contains(windowID)
    order = full
    joined(windowID)
    return ListPlace(
      index: full[..<position].filter(present.contains).count, isInMainSection: isInMainSection)
  }

  /// `windowID` is in the list again, however it came back: its placeholder is gone.
  package mutating func joined(_ windowID: WindowID) {
    away.remove(windowID)
    leftMainSection.remove(windowID)
  }

  /// A tab group shows another tab in `old`'s place: the placeholder, or the window placeholders
  /// come after, is `new` from now on.
  package mutating func replace(_ old: WindowID, with new: WindowID) {
    guard order.contains(old) else { return }
    order = order.map { $0 == old ? new : $0 }
    if away.remove(old) != nil { away.insert(new) }
    if leftMainSection.remove(old) != nil { leftMainSection.insert(new) }
  }

  /// A window that closed: window ids can be used again, and a new window must not take its
  /// place, nor be the window a placeholder comes after.
  package mutating func forget(_ windowID: WindowID) {
    order.removeAll { $0 == windowID }
    joined(windowID)
  }

  /// `windows` in their order, with each placeholder after the window it came after in `order`
  /// (placeholders included), or first.
  private func merged(with windows: [WindowID]) -> [WindowID] {
    guard !away.isEmpty else { return windows }
    var result = windows
    var inResult = Set(windows)
    for (index, windowID) in order.enumerated()
    where away.contains(windowID) && !inResult.contains(windowID) {
      let anchor = order[..<index].last { inResult.contains($0) }
      let position = anchor.flatMap { result.firstIndex(of: $0) }.map { $0 + 1 } ?? 0
      result.insert(windowID, at: position)
      inResult.insert(windowID)
    }
    return result
  }
}
