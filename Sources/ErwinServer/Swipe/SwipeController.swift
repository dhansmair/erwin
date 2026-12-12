import CoreGraphics
import ErwinCore

/// What a trackpad swipe moves when it begins, and where it settles when the fingers lift:
/// `SwipeSession` decides each step in between.
struct SwipeController {
  let context: ControllerContext

  /// What a swipe, sideways or `vertical`, at `location` would move, found without changing
  /// anything, so one that can't begin leaves a running slide and the focused display alone. Nil
  /// where it can't: swiping is off, tiling is off, a drag runs, no display lies under the
  /// pointer, there is no other workspace to go to, or a sideways swipe has nothing to move. The
  /// overview's swipe has its own switch (`gestures.overview`) and needs none of these.
  func route(vertical: Bool, at location: CGPoint, model: Model) -> SwipeRoute? {
    let axis = context.config.workspaces.axis
    if vertical, SwipeRoute(.vertical, axis: axis) == .overview { return .overview }
    guard context.config.gestures.swipe, context.isTiling(model), context.draggedWindow == nil,
      let position = model.displayPosition(under: location, in: context)
    else { return nil }
    let row = model.rows.entries[position].row
    let way: SwipeRoute.Way = vertical ? .vertical : .sideways(scrolls: row.current.scrolls)
    switch SwipeRoute(way, axis: axis) {
    case .workspaces: return row.count > 1 ? .workspaces : nil
    case .view: return .view
    case .overview, .nothing: return nil
    }
  }

  /// A sideways swipe of `route`, which `route(vertical:at:model:)` found, acts on the display
  /// under the pointer (`location`), which becomes the focused display. On a workspace whose
  /// layout scrolls, it scrolls the view and never switches workspaces. Along the row, pictures
  /// move instead of the windows where `slides.mode` gets them. No start if there is nowhere to
  /// go.
  func begin(
    _ route: SwipeRoute, at location: CGPoint, model: inout Model
  ) -> (start: SwipeStart?, effects: [Effect]) {
    model.focusDisplay(under: location, in: context)
    guard let display = context.display(for: model.rows.focusedKey) else { return (nil, []) }
    switch route {
    case .view:
      let (session, effects) = beginView(on: display, model: &model)
      return (session.map(SwipeStart.windows), effects)
    case .workspaces: return beginRow(on: display, model: &model)
    case .overview, .nothing: return (nil, [])
    }
  }

  /// A swipe up or down on workspaces one above the other acts on the display under the pointer,
  /// which becomes the focused display.
  func beginSteps(at location: CGPoint, model: inout Model) -> WorkspaceStepSwipe {
    model.focusDisplay(under: location, in: context)
    return WorkspaceStepSwipe()
  }

  private func beginView(
    on display: DisplayInfo, model: inout Model
  ) -> (session: SwipeSession?, effects: [Effect]) {
    let sync = SyncController(context: context).sync(model: &model)
    let row = model.rows.focused
    let scroll = ViewScroll(
      views: row.current.views(in: display.visibleFrame, gaps: context.gaps),
      current: row.current.firstVisible, on: display)
    return (scroll.map { SwipeSession(target: .view($0)) }, sync.effects)
  }

  private func beginRow(
    on display: DisplayInfo, model: inout Model
  ) -> (start: SwipeStart?, effects: [Effect]) {
    guard model.rows.focused.count > 1, let prev = model.rows.focused.index(of: .prev),
      let next = model.rows.focused.index(of: .next)
    else { return (nil, []) }
    let sync = SyncController(context: context).sync(model: &model)
    let workspaces = WorkspaceController(context: context)
    model.rows = context.rowsRememberingFloatingFrames(model.rows)
    if let prev = workspaces.pictureSwipeSide(
      to: prev, direction: .prev, on: display, rows: model.rows),
      let next = workspaces.pictureSwipeSide(
        to: next, direction: .next, on: display, rows: model.rows)
    {
      return (.pictures(PictureSwipe(prev: prev, next: next)), sync.effects)
    }
    let target = SwipeTarget.workspaceRow(
      prev: workspaces.slidePlan(to: prev, direction: .prev, on: display, rows: model.rows),
      next: workspaces.slidePlan(to: next, direction: .next, on: display, rows: model.rows))
    return (.windows(SwipeSession(target: target)), sync.effects)
  }

  /// The fingers lifted at `velocity`: the windows settle on a neighbouring workspace or view,
  /// or back where they began, and focus moves into the view if it left it.
  /// The fingers lifted at `velocity` on a swipe shown with pictures: where the pictures settle,
  /// and the focus moving into the workspace if the swipe switched.
  func end(
    _ swipe: PictureSwipe, velocity: Double, model: inout Model
  ) -> (ending: PictureSwipe.Ending, effects: [Effect]) {
    var swipe = swipe
    let ending = swipe.end(velocity: velocity, distance: context.config.gestures.swipeDistance)
    guard let target = ending.target else { return (ending, []) }
    model.rows.focused.select(target)
    return (ending, [.focusCurrentWorkspace])
  }

  func end(_ session: SwipeSession, velocity: Double, model: inout Model) -> [Effect] {
    var session = session
    guard
      let ending = session.end(velocity: velocity, distance: context.config.gestures.swipeDistance)
    else { return [] }
    var effects: [Effect] = [.place(ending.placements)]
    var focusMoves = false
    switch ending.destination {
    case .stay:
      break
    case .workspace(let index):
      model.rows.focused.select(index)
      focusMoves = true
    case .view(let firstVisible):
      focusMoves = model.rows.focused.current.scroll(toFirstVisible: firstVisible)
    }
    if let settle = ending.settle {
      effects.append(.animate(settle.transition(slideDuration: context.slideDuration)))
    }
    if focusMoves { effects.append(.focusCurrentWorkspace) }
    return effects
  }
}
