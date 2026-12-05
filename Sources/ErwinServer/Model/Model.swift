import ErwinCore

/// What erwind decides over. Controllers change it; `WindowManager` owns it.
struct Model: Equatable {
  var rows: DisplayRows
  var bookkeeping = WindowBookkeeping()
  var lateHandOver = LateHandOver()
  var tilingEnabled = true

  /// Another tab took the window's place: on its workspace, and in what is known of it.
  mutating func replace(_ old: WindowID, with new: WindowID) {
    rows.replace(old, with: new)
    bookkeeping.replace(old, with: new)
  }

  /// Whether the window moves and resizes freely: floated, or on a workspace whose layout places
  /// no windows.
  func floats(_ windowID: WindowID) -> Bool {
    bookkeeping.floated.contains(windowID)
      || rows.location(holding: windowID).map { location in
        rows[location.position][location.index].isFloating(windowID)
      } == true
  }

  /// Floating on its workspace, or floated on none.
  func isFloated(_ windowID: WindowID) -> Bool {
    bookkeeping.floated.contains(windowID)
      || rows.location(holding: windowID).map { location in
        rows[location.position][location.index].flags(of: windowID).contains(.floating)
      } == true
  }
}
