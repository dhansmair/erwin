import CoreGraphics

/// One list of windows shown as pages, each exactly one view wide, with its windows in columns of
/// rows. The view rests on a whole page; the other pages get frames off the area, and the
/// workspace parks them.
package struct PagesLayout: ScrollingLayout {
  package typealias State = PagesLayoutState

  package init() {}

  package func frames(
    of windows: [TiledWindow], state: PagesLayoutState, view: ViewAnchor<Int>, in area: CGRect,
    gaps: LayoutGaps
  ) -> [CGRect] {
    let shape = state.shape(for: windows.map(\.id))
    let shown = shape.page(of: view.window) ?? 0
    return zip(shape.pages.indices, shape.ranges).flatMap { page, range in
      let offset = CGFloat(page - shown) * Self.pageWidth(in: area, gaps: gaps)
      return zip(windows[range], Self.columns(of: shape.pages[page]).frames(in: area, gaps: gaps))
        .map { window, slot in
          Self.frame(of: window, in: slot, on: area, gaps: gaps).offsetBy(dx: offset, dy: 0)
        }
    }
  }

  /// Follows the dividers between the columns and the rows of the window's page. The page's outer
  /// edges are none.
  package func state(
    after resize: ResizedWindow, of windows: [TiledWindow], state: PagesLayoutState,
    in area: CGRect, gaps: LayoutGaps
  ) -> PagesLayoutState? {
    let ids = windows.map(\.id)
    let shape = state.shape(for: ids)
    guard let page = shape.page(of: resize.index) else { return nil }
    let columns = Self.columns(of: shape.pages[page])
    let index = resize.index - shape.ranges[page].lowerBound
    let slot = columns.frames(in: area, gaps: gaps)[index]
    let own = Self.frame(of: windows[resize.index], in: slot, on: area, gaps: gaps)
    let shown = frames(of: windows, state: state, view: resize.view, in: area, gaps: gaps)
    let frame = resize.frame.offsetBy(dx: own.minX - shown[resize.index].minX, dy: 0)
    let dragged = Self.slot(slot, of: own, draggedTo: frame)
    guard
      let weights = columns.changedWeights(
        afterResizing: index, to: dragged, in: area, gaps: gaps)
    else { return nil }
    var updated = state
    updated.resize(page: page, to: weights, for: ids)
    return updated
  }

  package func openingIndex(at index: Int, in windows: [WindowID], state: PagesLayoutState) -> Int {
    state.openingIndex(at: index, in: windows)
  }

  package static var takesStepsBack: Bool { true }

  package func pages(of windows: [WindowID], state: PagesLayoutState) -> [Range<Int>] {
    state.shape(for: windows).ranges
  }

  package func take(
    _ step: LayoutStep, with window: WindowID, in windows: inout [TiledWindow],
    state: inout PagesLayoutState
  ) -> StepOutcome? {
    let tiled = Dictionary(windows.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    var order = windows.map(\.id)
    let outcome = state.take(step, with: window, in: &order)
    windows = order.compactMap { tiled[$0] }
    return outcome
  }

  package func windows(
    _ side: Side, of index: Int, in windows: [WindowID], state: PagesLayoutState
  ) -> WindowsBeside {
    state.column(side, of: index, in: windows).map(WindowsBeside.column) ?? .nothing
  }

  /// The slot a window asks for that was dragged from `own` to `frame`. One wider than its slot
  /// keeps the slot's sides until it is dragged wider still, and then the one not dragged: its
  /// sides aren't the dividers, and dragging it narrower can't work.
  private static func slot(_ slot: CGRect, of own: CGRect, draggedTo frame: CGRect) -> CGRect {
    guard own.width > slot.width else { return frame }
    let isWider = frame.width > own.width + 1
    let minX = isWider && abs(frame.minX - own.minX) > 1 ? frame.minX : slot.minX
    let maxX = isWider && abs(frame.maxX - own.maxX) > 1 ? frame.maxX : slot.maxX
    return CGRect(x: minX, y: frame.minY, width: maxX - minX, height: frame.height)
  }

  /// From one page to the next: far enough that the next one lies wholly off the area.
  private static func pageWidth(in area: CGRect, gaps: LayoutGaps) -> CGFloat {
    area.width.rounded() - 2 * gaps.outer.rounded() + max(gaps.inner, gaps.outer).rounded()
  }

  private static func columns(of page: PagesShape.Page) -> ColumnLayout {
    ColumnLayout(
      rowCounts: page.map(\.heights.count), columnWeights: page.map(\.width),
      rowWeights: page.map(\.heights))
  }

  /// `slot`, or as wide as a window that can't be that narrow: it covers part of the window beside
  /// it rather than reaching past the page, where another display may be.
  private static func frame(
    of window: TiledWindow, in slot: CGRect, on area: CGRect, gaps: LayoutGaps
  ) -> CGRect {
    guard let narrowest = window.narrowest(in: area, gaps: gaps), narrowest > slot.width else {
      return slot
    }
    let page = IntegerBox(area, inset: gaps.outer).rect
    let width = min(narrowest, page.width)
    return CGRect(
      x: min(slot.minX, page.maxX - width), y: slot.minY, width: width, height: slot.height)
  }
}

extension PagesLayout {
  package func restingViews(
    of windows: [TiledWindow], state: PagesLayoutState, current: ViewAnchor<Int>, in area: CGRect,
    gaps: LayoutGaps
  ) -> [RestingView] {
    let shape = state.shape(for: windows.map(\.id))
    let shown = shape.page(of: current.window) ?? 0
    return shape.ranges.enumerated().map { page, range in
      RestingView(
        view: .start(range.lowerBound),
        offset: CGFloat(page) * Self.pageWidth(in: area, gaps: gaps), isCurrent: page == shown)
    }
  }

  package func fittedView(
    of windows: [TiledWindow], state: PagesLayoutState, from view: ViewAnchor<Int>,
    showing focused: Int?
  ) -> ViewAnchor<Int> {
    let shape = state.shape(for: windows.map(\.id))
    return shape.page(of: focused ?? view.window).map { .start(shape.ranges[$0].lowerBound) }
      ?? .start(0)
  }

  /// The focus goes to the window last used on the page, or its first.
  package func scrollTarget(
    to view: ViewAnchor<Int>, of windows: [TiledWindow], state: PagesLayoutState, used: [Int]
  ) -> ScrollTarget? {
    let shape = state.shape(for: windows.map(\.id))
    guard let range = shape.page(of: view.window).map({ shape.ranges[$0] }) else { return nil }
    return ScrollTarget(
      view: .start(range.lowerBound),
      focused: used.isEmpty ? nil : used.first(where: range.contains) ?? range.lowerBound)
  }

  /// The page keeps the view as long as it has a window; then the one after it does, or the one
  /// before.
  package func view(
    _ view: ViewAnchor<Int>, whenLeaving index: Int, of windows: [TiledWindow],
    state: PagesLayoutState
  ) -> ViewAnchor<Int>? {
    guard view.window == index else { return view }
    let shape = state.shape(for: windows.map(\.id))
    guard let range = shape.page(of: index).map({ shape.ranges[$0] }) else { return nil }
    let other =
      range.first { $0 != index }
      ?? (range.upperBound < windows.count
        ? range.upperBound : index - 1)
    return other >= 0 ? .start(other) : nil
  }
}
