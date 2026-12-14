/// The windows a layout places, in list order, with what was learned of the widths each allows.
package struct LayoutWindows: RandomAccessCollection, ExpressibleByArrayLiteral, Sendable {
  package let ids: [WindowID]
  package let widthLimits: WindowWidthLimits

  package init(_ ids: [WindowID], widthLimits: WindowWidthLimits = WindowWidthLimits()) {
    self.ids = ids
    self.widthLimits = widthLimits
  }

  /// `ids` with the widths each was seen to allow, as `states` learned them.
  init(_ ids: [WindowID], of states: LayoutStates) {
    self.init(ids, widthLimits: states.widthLimits)
  }

  package init(arrayLiteral ids: WindowID...) {
    self.init(ids)
  }

  package var startIndex: Int { ids.startIndex }
  package var endIndex: Int { ids.endIndex }

  package subscript(position: Int) -> WindowID { ids[position] }

  package func widthLimits(at index: Int) -> WidthLimits {
    widthLimits.limits(of: ids[index])
  }
}
