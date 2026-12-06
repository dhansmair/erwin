import ErwinCore

/// `window focus`: along the list, floated windows included unless skipped, and through tabs.
extension TilingController {
  /// `focus.floating = "skip"`: `window focus next` and `prev` go by the tiled windows only.
  private var skipsFloating: Bool { context.config.focus.floating == .skip }

  func focus(_ target: ListTarget, model: inout Model) throws(Refusal) -> Decision {
    let before = context.viewSnapshot(of: model.rows)
    guard
      let windowID = model.rows.focused.current.focus(target, skippingFloating: skipsFloating)
    else { throw noWindow }
    // In a scrolling layout, focusing a window out of view scrolls to it.
    let scroll = before?.scroll(to: model.rows.focused.current).map(Effect.animate)
    return Decision(effects: (scroll.map { [$0] } ?? []) + [.focus(windowID)])
  }

  private var noWindow: Refusal { .error("no window to focus") }

  /// What `window focus next` or `prev` does instead when `focus.tabs` walks tabs.
  func tabTarget(standingFor target: ListTarget) -> TabTarget? {
    guard context.config.focus.tabs == .within else { return nil }
    return TabTarget(walking: target)
  }

  /// The tab positions `focus(_:tabs:model:)` needs, each asked of its app with `read`: the
  /// window in front's, and the window the focus moves to's if it leaves that group. An app may
  /// not answer, so it is asked only when needed.
  func tabs(
    for target: TabTarget, model: Model, read: (WindowID) -> TabPosition?
  ) -> [WindowID: TabPosition] {
    let workspace = model.rows.focused.current
    var tabs: [WindowID: TabPosition] = [:]
    let front = workspace.lastFocused
    if let front { tabs[front] = read(front) }
    let entered = workspace.windowToEnter(
      target, from: front.flatMap { tabs[$0] }, skippingFloating: skipsFloating)
    if let entered, entered != front { tabs[entered] = read(entered) }
    return tabs
  }

  /// Shows a tab beside the shown one in the focused window's group, which needs its app in
  /// front for the keys to reach the tab; past the group's last or first tab, focuses the next
  /// or previous window, as `focus(_: ListTarget)` does, and shows its first or last tab. A tab
  /// is selected after the focus, as a press on a window behind would switch it silently.
  func focus(_ target: TabTarget, tabs: [WindowID: TabPosition], model: inout Model)
    throws(Refusal) -> Decision
  {
    let before = context.viewSnapshot(of: model.rows)
    switch model.rows.focused.current.focus(target, tabs: tabs, skippingFloating: skipsFloating) {
    case nil:
      throw noWindow
    case .tab(let index, let group):
      let front: [Effect] = context.registry.focusedID == group ? [] : [.focus(group)]
      return Decision(effects: front + [.selectTab(index, group: group)])
    case .window(let windowID, let tab):
      let scroll = before?.scroll(to: model.rows.focused.current).map(Effect.animate)
      let select = tab.map { [Effect.selectTab($0, group: windowID)] } ?? []
      // A lone group wraps onto itself: in front already, it only needs the tab.
      let isInFront = tab != nil && context.registry.focusedID == windowID
      let focus: [Effect] = isInFront ? [] : [.focus(windowID)]
      return Decision(effects: (scroll.map { [$0] } ?? []) + focus + select)
    }
  }
}
