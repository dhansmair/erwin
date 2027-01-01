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
    let shown = frames(of: windows, state: state, view: resize.view, in: area, gaps: gaps)
    let dragged = Self.moving(slot, as: shown[resize.index], to: resize.frame)
    guard
      let weights = columns.changedWeights(
        afterResizing: index, to: dragged, in: area, gaps: gaps)
    else { return nil }
    var updated = state
    updated.resize(page: page, to: weights, for: ids)
    return updated
  }

  package func openingIndex(at index: Int, count: Int, state: PagesLayoutState) -> Int {
    state.openingIndex(at: index)
  }

  /// `slot` with its edges moved as far as the user dragged those of its window, which can be
  /// `shown` elsewhere: on another page, or wider than its slot.
  private static func moving(_ slot: CGRect, as shown: CGRect, to frame: CGRect) -> CGRect {
    CGRect(
      x: slot.minX + frame.minX - shown.minX, y: slot.minY + frame.minY - shown.minY,
      width: slot.width + frame.width - shown.width,
      height: slot.height + frame.height - shown.height)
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

  package func scrollTarget(
    to view: ViewAnchor<Int>, of windows: [TiledWindow], state: PagesLayoutState, focused: Int?
  ) -> ScrollTarget? {
    let shape = state.shape(for: windows.map(\.id))
    guard let range = shape.page(of: view.window).map({ shape.ranges[$0] }) else { return nil }
    return ScrollTarget(
      view: .start(range.lowerBound),
      focused: focused?.clamped(to: range.lowerBound...(range.upperBound - 1)))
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
