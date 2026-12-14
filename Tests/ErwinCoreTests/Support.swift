import CoreGraphics

@testable import ErwinCore

/// Window ids from plain numbers.
func ids(_ values: UInt32...) -> [WindowID] { values.map(WindowID.init) }

/// A workspace holding `values` in order, with `focus` focused if given.
func makeWorkspace(_ values: UInt32..., focus: UInt32? = nil) -> Workspace {
  var workspace = Workspace()
  for value in values { workspace.insert(WindowID(value)) }
  if let focus { workspace.setFocus(WindowID(focus)) }
  return workspace
}

/// Windows 1 to `count`.
func windowIDs(count: Int) -> [WindowID] {
  (0..<count).map { WindowID(UInt32($0 + 1)) }
}

extension Layout {
  /// The frames for windows 1 to `count`, as most tests ask for them.
  func frames(
    count: Int, in area: CGRect, state: State = State(), gaps: LayoutGaps = LayoutGaps()
  ) -> [CGRect] {
    frames(of: windowIDs(count: count).map { TiledWindow($0) }, state: state, in: area, gaps: gaps)
  }

  /// `state(after:of:state:in:gaps:)` for windows 1 to `count`.
  func state(
    afterResizing index: Int, to frame: CGRect, count: Int, in area: CGRect,
    state: State = State(), gaps: LayoutGaps = LayoutGaps()
  ) -> State? {
    self.state(
      after: ResizedWindow(index: index, frame: frame, view: .start(0)),
      of: windowIDs(count: count).map { TiledWindow($0) },
      state: state, in: area, gaps: gaps)
  }
}

extension Workspace {
  /// Sets the strip's columns: windows listed together share a column, and `full` ones are full
  /// columns.
  mutating func setColumns(_ columns: [[UInt32]] = [], full: [UInt32] = []) {
    update(\.strip) { strip, _ in
      strip = StripLayoutState(
        columns: columns.map { $0.map(WindowID.init) }, full: Set(full.map(WindowID.init)))
    }
  }

  /// The strip's columns, each as its windows.
  var stripColumns: [[WindowID]] {
    layoutStates.strip.columns(of: windows).columns.map { $0.map { windows[$0] } }
  }

  func place(of windowID: WindowID) -> ColumnPlace? {
    columnPlace(of: windowID)
  }

  @discardableResult
  mutating func shrink(_ windowID: WindowID) -> ColumnChange {
    changeColumn(of: windowID) { $0.shrink($1, in: $2) }
  }

  @discardableResult
  mutating func grow(_ windowID: WindowID) -> ColumnChange {
    changeColumn(of: windowID) { $0.grow($1, in: $2) }
  }

  @discardableResult
  mutating func adjustRatio(by delta: Double) -> Bool {
    update(\.tall) { tall, _ in tall.adjustRatio(by: delta) }
  }
}

/// Windows without width limits, where placed and set widths are the same.
extension StripLayoutState {
  func place(of windowID: WindowID, in windows: [WindowID]) -> ColumnPlace? {
    place(of: windowID, in: windows.map { TiledWindow($0) })
  }

  func widths(of windows: [WindowID]) -> [Int] {
    widths(of: windows.map { TiledWindow($0) })
  }
}
