/// The windows sent away from a workspace, and where each was, so a window moved back takes the
/// place it left. It is as if each left a placeholder in the list: `order` is the list as it was
/// when a window last left or came back, placeholders included. The windows there now are taken
/// in their order now, with the placeholders between them after the window each came after, so
/// what changed meanwhile (windows joining, swaps, a layout change) needs no bookkeeping.
/// Remembering neighbours instead went wrong once two windows were away at once.
package struct Departures: Equatable, Sendable {
  private var order: [WindowID] = []
  private var away: Set<WindowID> = []

  package init() {}

  /// `windowID` leaves `windows`, the tiled windows in order, itself still among them.
  package mutating func leave(_ windowID: WindowID, from windows: [WindowID]) {
    order = merged(with: windows)
    away.insert(windowID)
  }

  /// Where `windowID` goes among `windows` if it comes back (`nil` if it never left from here),
  /// and its placeholder is used up.
  package mutating func returnIndex(of windowID: WindowID, among windows: [WindowID]) -> Int? {
    guard away.contains(windowID), !windows.contains(windowID) else { return nil }
    let full = merged(with: windows)
    guard let position = full.firstIndex(of: windowID) else { return nil }
    let present = Set(windows)
    order = full
    away.remove(windowID)
    return full[..<position].filter(present.contains).count
  }

  /// Drops the placeholders of windows not in `open`: a window id can be used again, and a new
  /// window must not take a closed one's place.
  package mutating func forget(keepingOnly open: Set<WindowID>) {
    guard !away.isSubset(of: open) else { return }
    away.formIntersection(open)
    order.removeAll { !open.contains($0) }
  }

  /// `windows` in their order, with each placeholder after the window it came after in `order`
  /// (placeholders included), or first.
  private func merged(with windows: [WindowID]) -> [WindowID] {
    guard !away.isEmpty else { return windows }
    let present = Set(windows)
    var result = windows
    for (index, windowID) in order.enumerated()
    where away.contains(windowID) && !present.contains(windowID) {
      let anchor = order[..<index].last { result.contains($0) }
      let position = anchor.flatMap { result.firstIndex(of: $0) }.map { $0 + 1 } ?? 0
      result.insert(windowID, at: position)
    }
    return result
  }
}
