import ErwinCore

/// `window focus`: along the list, floated windows included unless skipped, and through tabs.
extension TilingController {
  /// `focus.floating = "skip"`: `window focus next` and `prev` go by the tiled windows only.
  private var skipsFloating: Bool { context.config.focus.floating == .skip }

  /// With a `scope` wider than the workspace, the walk goes on past its last window to the next
  /// workspace with one, as `DisplayRows.windowStep` decides.
  func focus(_ target: ListTarget, within scope: StepScope = .workspace, model: inout Model)
    throws(Refusal) -> Decision
  {
    if case .onWorkspace(let number, let window) = step(target, within: scope, model: model) {
      return try WorkspaceController(context: context).enter(
        window, onWorkspace: number, going: target, model: &model)
    }
    let before = context.focusedArrangement(in: model.rows)
    guard
      let windowID = model.rows.focused.current.focus(target, skippingFloating: skipsFloating)
    else { throw noWindow }
    return Decision(effects: scroll(from: before, model.rows) + [.focus(windowID)])
  }

  private var noWindow: Refusal { .declined("no window to focus") }

  /// In a scrolling layout, focusing a window out of view scrolls to it.
  private func scroll(from before: [Placement], _ rows: DisplayRows) -> [Effect] {
    let after = context.focusedArrangement(in: rows)
    return context.retile(from: before, to: after, in: rows, over: nil).map { [.animate($0)] } ?? []
  }

  private func step(_ target: ListTarget, within scope: StepScope, model: Model) -> WindowStep {
    model.rows.windowStep(target, within: scope, skippingFloating: skipsFloating)
  }

  /// Where a tab walk goes on to another workspace: past the last tab of the last window.
  private func step(
    _ target: TabTarget, within scope: StepScope, tabs: [WindowID: TabPosition], model: Model
  ) -> WindowStep {
    let shown = model.rows.focused.current.lastFocused.flatMap { tabs[$0] }
    guard Workspace.leavesGroup(target, showing: shown) else { return .inWorkspace }
    return step(target.listTarget, within: scope, model: model)
  }

  /// What `window focus next` or `prev` does instead when `focus.tabs` walks tabs.
  func tabTarget(standingFor target: ListTarget) -> TabTarget? {
    guard context.config.focus.tabs == .within else { return nil }
    return TabTarget(walking: target)
  }

  /// The tab positions `focus(_:tabs:model:)` needs, each asked of its app with `read`: the
  /// window in front's, and the window the focus moves to's if it leaves that group. An app may
  /// not answer, so it is asked only when needed.
  func tabs(
    for target: TabTarget, within scope: StepScope = .workspace, model: Model,
    read: (WindowID) -> TabPosition?
  ) -> [WindowID: TabPosition] {
    let workspace = model.rows.focused.current
    var tabs: [WindowID: TabPosition] = [:]
    let front = workspace.lastFocused
    if let front { tabs[front] = read(front) }
    if case .onWorkspace(_, let window) = step(target, within: scope, tabs: tabs, model: model) {
      tabs[window] = read(window)
      return tabs
    }
    let entered = workspace.windowToEnter(
      target, from: front.flatMap { tabs[$0] }, skippingFloating: skipsFloating)
    if let entered, entered != front { tabs[entered] = read(entered) }
    return tabs
  }

  /// Shows a tab beside the shown one in the focused window's group, which needs its app in
  /// front for the keys to reach the tab; past the group's last or first tab, focuses the next
  /// or previous window, as `focus(_: ListTarget)` does, and shows its first or last tab. A tab
  /// is selected after the focus, as a press on a window behind would switch it silently.
  func focus(
    _ target: TabTarget, within scope: StepScope = .workspace, tabs: [WindowID: TabPosition],
    model: inout Model
  ) throws(Refusal) -> Decision {
    if case .onWorkspace(let number, let window) = step(
      target, within: scope, tabs: tabs, model: model)
    {
      let entered = try WorkspaceController(context: context).enter(
        window, onWorkspace: number, going: target.listTarget, model: &model)
      let tab = tabs[window].flatMap { Workspace.tabEntered(target, showing: $0) }
      return Decision(
        effects: entered.effects + (tab.map { [.selectTab($0, group: window)] } ?? []))
    }
    let before = context.focusedArrangement(in: model.rows)
    switch model.rows.focused.current.focus(target, tabs: tabs, skippingFloating: skipsFloating) {
    case nil:
      throw noWindow
    case .tab(let index, let group):
      let front: [Effect] = context.registry.focusedID == group ? [] : [.focus(group)]
      return Decision(effects: front + [.selectTab(index, group: group)])
    case .window(let windowID, let tab):
      let scroll = scroll(from: before, model.rows)
      let select = tab.map { [Effect.selectTab($0, group: windowID)] } ?? []
      // A lone group wraps onto itself: in front already, it only needs the tab.
      let isInFront = tab != nil && context.registry.focusedID == windowID
      let focus: [Effect] = isInFront ? [] : [.focus(windowID)]
      return Decision(effects: scroll + focus + select)
    }
  }
}
