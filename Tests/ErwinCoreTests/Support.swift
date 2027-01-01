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
    layoutStates.strip.place(of: windowID, in: layoutStates.tiledWindows(windows))
  }

  @discardableResult
  mutating func shrink(_ windowID: WindowID) -> StepOutcome {
    changeStrip(.shrink, windowID)
  }

  @discardableResult
  mutating func grow(_ windowID: WindowID) -> StepOutcome {
    changeStrip(.grow, windowID)
  }

  /// A step of the strip, whatever the workspace's layout.
  private mutating func changeStrip(_ step: LayoutStep, _ windowID: WindowID) -> StepOutcome {
    var tiled = layoutStates.tiledWindows(windows)
    return update(\.strip) { strip, _ in
      StripLayout().take(step, with: windowID, in: &tiled, state: &strip) ?? .notInList
    }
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

/// Workspaces in `pages` as `devdocs/workspace-model.md` draws them: `*A B/C │ D` is A, in use,
/// beside B above C, and D on a page of its own.
extension Workspace {
  init(drawn text: String, limits: PageLimits = PageLimits()) {
    self.init(layout: .pages)
    let pages = text.split(separator: "│").map { page in
      page.split(separator: " ").map { $0.split(separator: "/").map(String.init) }
    }
    for name in pages.joined().joined() { append(Self.window(name)) }
    setPageLimits(limits)
    update(\.pages) { state, _ in
      state.restore(
        PagesShape(
          pages: pages.map { page in
            page.map { .init(width: 1, heights: $0.map { _ in 1 }) }
          }))
    }
    for name in pages.joined().joined() where name.hasPrefix("*") { setFocus(Self.window(name)) }
  }

  var drawing: String {
    drawnPages.map { page in
      page.map { $0.map(name).joined(separator: "/") }.joined(separator: " ")
    }.joined(separator: " │ ")
  }

  /// Each page's columns of windows.
  var drawnPages: [[[WindowID]]] {
    Pages(windows, shape: pagesShape).pages.map { $0.columns.map { $0.rows.map(\.window) } }
  }

  var pagesShape: PagesShape { layoutStates.pages.shape(for: windows) }

  /// A step with the window in use.
  @discardableResult
  mutating func take(_ step: LayoutStep) -> StepOutcome? {
    focused.flatMap { take(step, with: $0) }
  }

  private func name(_ window: WindowID) -> String {
    (window == focused ? "*" : "") + String(UnicodeScalar(UInt8(64 + window.rawValue)))
  }

  private static func window(_ name: String) -> WindowID {
    WindowID(UInt32(name.last?.asciiValue ?? 64) - 64)
  }
}

/// Park and Miller's generator: random sequences that are the same in every run.
struct ParkMiller: RandomNumberGenerator {
  var state: UInt64

  mutating func next() -> UInt64 {
    (0..<3).reduce(0) { bits, _ in
      state = state * 16807 % 2_147_483_647
      return bits << 22 ^ state
    }
  }
}
