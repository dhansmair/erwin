import CoreGraphics

/// niri's scrolling layout: the windows form one long row of columns without gaps, left to right
/// in list order, and the display shows a view of it, so a column can be partly in view. Columns
/// wholly out of view get frames off the area; the workspace parks them.
package struct StripLayout: ScrollingLayout {
  package typealias State = StripLayoutState

  package init() {}

  package func frames(
    of windows: [TiledWindow], state: StripLayoutState, view: ViewAnchor<Int>, in area: CGRect,
    gaps: LayoutGaps
  ) -> [CGRect] {
    let columns = state.columns(of: windows)
    guard !columns.columns.isEmpty else { return [] }
    let viewPosition = columns.position(of: columns.columnView(of: view))
    let geometry = StripGeometry(area: area, gaps: gaps)
    var frames = Array(repeating: CGRect.zero, count: windows.count)
    for (column, members) in columns.columns.enumerated() {
      let position = columns.offset(of: column) - viewPosition
      let columnWidth = columns.widths[column]
      let left = geometry.left(ofColumnAt: position, width: columnWidth)
      let width = geometry.width(of: columnWidth, at: position)
      let weights = state.rowWeights(inColumnOf: windows[members[0]].id, count: members.count)
      for (member, row) in zip(members, geometry.rows(weights: weights)) {
        frames[member] =
          IntegerBox(minX: left, minY: row.origin, width: width, height: row.length)
          .rect
      }
    }
    return frames
  }

  /// Follows a column's side edges, which set its width, and the dividers between its windows.
  /// The column measures the same anywhere in the view, but for a point between the two halves.
  /// The edge between two columns wholly in view is their divider: they share out the width they
  /// had, as `tall`'s columns do, so two columns that fill the view keep filling it.
  package func state(
    after resize: ResizedWindow, of windows: [TiledWindow], state: StripLayoutState,
    in area: CGRect,
    gaps: LayoutGaps
  ) -> StripLayoutState? {
    let columns = state.columns(of: windows)
    guard windows.indices.contains(resize.index), let column = columns.column(of: resize.index)
    else { return nil }
    let windowID = windows[resize.index].id
    let geometry = StripGeometry(area: area, gaps: gaps)
    let oldWidth = columns.widths[column]
    let widthMoved =
      abs(resize.frame.width - CGFloat(geometry.width(of: oldWidth, at: 0))) > 1
    let width = widthMoved ? geometry.columnWidth(spanning: resize.frame.width) : oldWidth
    let members = columns.columns[column]
    let oldHeights = state.rowWeights(inColumnOf: windowID, count: members.count)
    let heights =
      Self.heights(
        afterResizing: resize.index - members[0], to: resize.frame, of: oldHeights, in: area,
        gaps: gaps) ?? oldHeights
    guard width != oldWidth || heights != oldHeights else { return nil }
    let partner =
      widthMoved
      ? self.partner(
        of: column, in: columns, after: resize,
        before: frames(
          of: windows, state: state, view: resize.view, in: area, gaps: gaps)[resize.index])
      : nil
    var updated = state
    updated.resize(
      columnOf: windowID, in: windows, width: width, heights: heights,
      sharingWith: partner.map { windows[columns.columns[$0][0]].id })
    return updated
  }

  /// The column on the side of the edge `resize` moved, from where the window was `before`,
  /// when it and `column` are both wholly in view.
  private func partner(
    of column: Int, in columns: StripColumns, after resize: ResizedWindow, before: CGRect
  ) -> Int? {
    let leadingMoved = abs(resize.frame.minX - before.minX) > 1
    let trailingMoved = abs(resize.frame.maxX - before.maxX) > 1
    guard leadingMoved != trailingMoved else { return nil }
    let partner = trailingMoved ? column + 1 : column - 1
    let visible = columns.visible(at: columns.position(of: columns.columnView(of: resize.view)))
    guard visible.contains(column), visible.contains(partner) else { return nil }
    return partner
  }

  /// The row heights after `row` of a column is resized to `frame`, as `tall` follows the
  /// dividers in one of its columns; `nil` when no divider moved.
  private static func heights(
    afterResizing row: Int, to frame: CGRect, of weights: [Double], in area: CGRect,
    gaps: LayoutGaps
  ) -> [Double]? {
    let stack = ColumnLayout(rowCounts: [weights.count], columnWeights: [1], rowWeights: [weights])
    let slot = stack.frames(in: area, gaps: gaps)[row]
    let level = CGRect(x: slot.minX, y: frame.minY, width: slot.width, height: frame.height)
    return stack.resize(index: row, to: level, in: area, gaps: gaps)?
      .rows(inColumn: 0, count: weights.count)
  }
}

extension StripLayout {
  package func restingViews(
    of windows: [TiledWindow], state: StripLayoutState, current: ViewAnchor<Int>, in area: CGRect,
    gaps: LayoutGaps
  ) -> [RestingView] {
    let columns = state.columns(of: windows)
    let geometry = StripGeometry(area: area, gaps: gaps)
    let current = columns.clamped(columns.columnView(of: current))
    return columns.restingViews(current: current).map { view in
      RestingView(
        view: columns.windowView(of: view),
        offset: CGFloat(geometry.left(at: columns.position(of: view)) - geometry.left(at: 0)),
        isCurrent: view == current)
    }
  }

  package func fittedView(
    of windows: [TiledWindow], state: StripLayoutState, from view: ViewAnchor<Int>,
    showing focused: Int?
  ) -> ViewAnchor<Int> {
    let columns = state.columns(of: windows)
    guard !columns.columns.isEmpty else { return .start(0) }
    let fitted = columns.fitted(
      previous: columns.columnView(of: view), focused: focused.flatMap(columns.column(of:)))
    return columns.windowView(of: fitted)
  }

  package func take(
    _ step: LayoutStep, with window: WindowID, in windows: inout [TiledWindow],
    state: inout StripLayoutState
  ) -> StepOutcome? {
    switch step {
    case .grow: return state.grow(window, in: windows)
    case .shrink: return state.shrink(window, in: windows)
    case .move: return nil
    case .swap(let side):
      guard let index = windows.firstIndex(where: { $0.id == window }) else { return .notInList }
      let other = index + side.step
      // The far end is out of view, so going round would scroll the whole strip.
      guard windows.indices.contains(other) else { return .atTheEnd }
      windows.swapAt(index, other)
      return .changed
    }
  }

  package func placeDescription(
    of window: WindowID, in windows: [TiledWindow], state: StripLayoutState
  ) -> String? {
    state.place(of: window, in: windows)?.description
  }

  package func scrollTarget(
    to view: ViewAnchor<Int>, of windows: [TiledWindow], state: StripLayoutState, used: [Int]
  ) -> ScrollTarget? {
    let focused = used.first
    let columns = state.columns(of: windows)
    guard let target = view.flatMap(columns.column(of:)).map(columns.clamped) else { return nil }
    let visible = columns.visible(at: columns.position(of: target))
    guard let focusedColumn = focused.flatMap(columns.column(of:)),
      !visible.contains(focusedColumn), !visible.isEmpty
    else { return ScrollTarget(view: columns.windowView(of: target), focused: focused) }
    let nearest = focusedColumn < visible.lowerBound ? visible.lowerBound : visible.upperBound - 1
    return ScrollTarget(view: columns.windowView(of: target), focused: columns.columns[nearest][0])
  }

  /// A column that stays (another window of it is left) keeps the view. One that goes moves a
  /// view ending at it to the end of the column before, and one starting at it to the start of
  /// the column after, so the windows on the anchored side stay where they are.
  package func view(
    _ view: ViewAnchor<Int>, whenLeaving index: Int, of windows: [TiledWindow],
    state: StripLayoutState
  ) -> ViewAnchor<Int>? {
    guard view.window == index else { return view }
    let columns = state.columns(of: windows).columns
    guard let column = columns.firstIndex(where: { $0.contains(index) }) else { return nil }
    if let other = columns[column].first(where: { $0 != index }) { return view.map { _ in other } }
    let before = column > 0 ? columns[column - 1][0] : nil
    let after = column + 1 < columns.count ? columns[column + 1][0] : nil
    switch view {
    case .end: return before.map { .end($0) } ?? after.map { .start($0) }
    case .start: return after.map { .start($0) } ?? before.map { .start($0) }
    }
  }

  /// A window joining the list lands after the column it would fall into, never inside it, so
  /// only `shrink` makes a column longer; a window that already belongs to that column (one
  /// arriving late after a restart) goes back into it.
  package func insertionIndex(
    for windowID: WindowID, at index: Int, of windows: [TiledWindow], state: StripLayoutState
  ) -> Int {
    let columns = state.columns(of: windows)
    guard let column = columns.column(of: index), let first = columns.columns[column].first,
      let last = columns.columns[column].last, first < index,
      !state.isInColumn(windowID, with: windows[first].id)
    else { return index }
    return last + 1
  }
}
