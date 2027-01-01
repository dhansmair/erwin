import CoreGraphics

extension Workspace {
  /// Changes one layout's state, then fits the view to it, since the change may have moved the
  /// focused window out of view.
  @discardableResult
  package mutating func update<State: LayoutState, Result>(
    _ state: WritableKeyPath<LayoutStates, State>,
    _ change: (inout State, _ windows: [WindowID]) -> Result
  ) -> Result {
    let result = change(&layoutStates[keyPath: state], windows)
    refitView()
    return result
  }

  package mutating func setPageLimits(_ limits: PageLimits) {
    var pages = layoutStates.pages
    pages.setLimits(limits, for: windows)
    guard pages != layoutStates.pages else { return }
    layoutStates.pages = pages
    refitView()
  }

  /// `grow` or `shrink` on the strip column of `windowID`, from the widths its windows have on
  /// screen.
  package mutating func changeColumn(
    of windowID: WindowID,
    _ change: (inout StripLayoutState, WindowID, [TiledWindow]) -> ColumnChange
  ) -> ColumnChange {
    let result = change(&layoutStates.strip, windowID, layoutStates.tiledWindows(windows))
    refitView()
    return result
  }

  /// Where `windowID` sits in the strip, its column as wide as placed.
  package func columnPlace(of windowID: WindowID) -> ColumnPlace? {
    layoutStates.strip.place(of: windowID, in: layoutStates.tiledWindows(windows))
  }

  /// The strip's column widths, as placed.
  package var columnWidths: [Int] {
    layoutStates.strip.widths(of: layoutStates.tiledWindows(windows))
  }

  /// `windowID`, now in this workspace, brings its per-window layout state from `other`.
  mutating func adopt(_ windowID: WindowID, from other: LayoutStates) {
    guard tiles(windowID) else { return }
    layoutStates.adopt(windowID, from: other)
    refitView()
  }

  /// Follows the user resizing `windowID` to `frame`: the layout moves the dividers whose edges
  /// were dragged. Returns whether the layout states changed.
  @discardableResult
  package mutating func resize(
    _ windowID: WindowID, to frame: CGRect, in area: CGRect, gaps: LayoutGaps
  ) -> Bool {
    guard let index = windows.firstIndex(of: windowID),
      let updated = layout.bound.states(
        after: ResizedWindow(index: index, frame: frame, view: viewAnchor), of: windows,
        states: layoutStates,
        in: area, gaps: gaps),
      updated != layoutStates
    else { return false }
    layoutStates = updated
    return true
  }

  /// Learns from a placement of `windowID` on `area` the widths it allows, and fits the view to
  /// the columns that changed. Returns whether the windows' frames changed: a layout that gives
  /// every window its share whatever it allows keeps them.
  package mutating func learnWidth(
    of windowID: WindowID, asked: CGRect, landed: CGRect, in area: CGRect, gaps: LayoutGaps
  ) -> Bool {
    let before = arrangement(in: area, gaps: gaps)
    guard
      layoutStates.learnWidth(of: windowID, asked: asked, landed: landed, in: area, gaps: gaps)
    else { return false }
    refitView()
    return arrangement(in: area, gaps: gaps) != before
  }

  /// Drops the limits of `windowID`, which a report contradicted, and learns no more for it.
  /// Returns whether the windows' frames on `area` changed.
  package mutating func distrustWidthLimits(
    of windowID: WindowID, in area: CGRect, gaps: LayoutGaps
  ) -> Bool {
    let before = arrangement(in: area, gaps: gaps)
    layoutStates.distrustWidthLimits(of: windowID)
    refitView()
    return arrangement(in: area, gaps: gaps) != before
  }

  /// The view stays put while a resize goes on, so the dragged edge doesn't scroll away; once it
  /// ends, the view fits the focused window again.
  package mutating func endResize() {
    refitView()
  }

  /// Where a window that opens goes: right after the focused one, or at the end, unless the
  /// layout has it elsewhere.
  var insertionIndex: Int {
    openingIndex(at: focusedIndex.map { $0 + 1 } ?? windows.count)
  }

  func openingIndex(at index: Int) -> Int {
    layout.bound.openingIndex(at: index, in: windows, states: layoutStates)
  }

  /// Where `windowID`, joining the list at `index`, goes: the strip moves it out of a column.
  func joiningIndex(of windowID: WindowID, at index: Int) -> Int {
    layout.bound.insertionIndex(for: windowID, at: index, of: windows, states: layoutStates)
  }

  /// Switches to the layout after this one in `cycle` (see `LayoutKind.next(in:)`).
  package mutating func cycleLayout(through cycle: [LayoutKind] = LayoutKind.defaultCycle) {
    layout = layout.next(in: cycle)
  }

  /// Every window's frame, in list order. In the strip layout, windows out of view get frames
  /// off the area.
  package func arrangement(in area: CGRect, gaps: LayoutGaps) -> [Placement] {
    let frames = layout.bound.frames(
      of: windows, states: layoutStates, view: viewAnchor, in: area, gaps: gaps)
    return zip(windows, frames).map { Placement(id: $0, frame: $1) }
  }

  /// The windows in view and where they go, in list order. That is every window, except in the
  /// strip layout.
  package func placements(on display: DisplayInfo, gaps: LayoutGaps) -> [Placement] {
    arrangement(in: display.visibleFrame, gaps: gaps).filter { display.shows($0.frame) }
  }

  /// The windows out of view: only in a layout that scrolls.
  package func offView(on display: DisplayInfo, gaps: LayoutGaps) -> [WindowID] {
    arrangement(in: display.visibleFrame, gaps: gaps).filter { !display.shows($0.frame) }.map(\.id)
  }

  /// `view` by window index; the first window's start if there is none.
  var viewAnchor: ViewAnchor<Int> {
    view?.flatMap { windows.firstIndex(of: $0) } ?? .start(0)
  }

  var focusedIndex: Int? {
    focused.flatMap { windows.firstIndex(of: $0) }
  }
}
