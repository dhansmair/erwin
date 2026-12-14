import CoreGraphics
import ErwinCore
import ErwinRuntime

/// Dragging a tiled window, by its title bar or edges or with the modifier: when a drag starts,
/// what the preview shows, how the layout follows a resize, and what a drop does. `DragSession`
/// decides the preview and the drop; this changes the lists and says which windows move.
struct DragController {
  /// What a window update means for the drag: the drag it starts or goes on with, and the frame
  /// of a resize for the layout to follow.
  struct Step {
    var session: DragSession
    var pendingFrame: CGRect?
  }

  let context: ControllerContext

  /// Only one window counts per drag, the first that leaves its slot while the button is down,
  /// so the updates that erwind's own moves of the other windows cause are ignored. The dragged
  /// window itself is never moved mid-drag (that would fight the user); it snaps into its slot
  /// on release. A window that was only moved, not resized, changes nothing until then.
  ///
  /// The drag works on the dragged window's own display, whichever display has focus: the focus
  /// event of a window the user starts dragging can arrive after its first moves. Starting a
  /// drag focuses that display. `nil` when the update means nothing to a drag.
  ///
  /// A drag that changes the window's size from what it was before the drag is a resize. Not
  /// its slot's: an app may keep a window smaller than its slot (System Settings keeps its width).
  func windowUpdated(
    _ window: WindowInfo, from previous: CGRect?, session: DragSession?, model: inout Model
  ) -> Step? {
    let tiling = context.tiling(of: model.rows)
    guard context.isPrimaryButtonDown, context.isTiling(model), context.allowsDrag,
      let position = tiling.onScreenPosition(of: window.id)
    else { return nil }
    // erwind moves a grabbed window itself: the updates are its own.
    if let session, session.windowID != window.id || session.grab != nil { return nil }
    guard let slot = tiling.slot(of: window.id) else { return nil }
    var step: Step
    if let session {
      step = Step(session: session)
    } else {
      guard !window.frame.isClose(to: slot.frame) else { return nil }
      step = Step(session: DragSession(windowID: window.id, startFrame: previous ?? slot.frame))
      model.rows.focus(model.rows.entries[position].key)
      context.log.info(
        "window dragging started - \(context.name(of: window.id)) - on display \(position + 1)")
    }
    // Over another display, a window can change size on its own (another scale, terminals
    // snapping to cells): that is still a move, not a resize.
    guard window.frame.hasOtherSize(than: step.session.startFrame ?? slot.frame),
      !isOverAnotherDisplay(window, than: position, in: model.rows)
    else { return step }
    if !step.session.isResize {
      context.log.info("window resizing started - \(context.name(of: window.id)) - by its edges")
    }
    step.session.isResize = true
    step.pendingFrame = window.frame
    return step
  }

  /// The layout follows `windowID` having been resized to `frame`, and every other window now
  /// out of its slot moves, parking if the resize pushed it out of view. A grabbed window moves
  /// too (`movesItself` is false): no app is resizing it. It never parks: it stays under the
  /// pointer, reaching past the display's edge if it must, until the resize ends.
  func follow(
    _ windowID: WindowID, to frame: CGRect, movesItself: Bool, model: inout Model
  ) -> [Effect] {
    let tiling = context.tiling(of: model.rows)
    guard let position = tiling.onScreenPosition(of: windowID),
      let display = context.display(for: model.rows.entries[position].key),
      model.rows[position].current.resize(
        windowID, to: frame, in: display.visibleFrame, gaps: context.gaps)
    else { return [] }
    let workspace = model.rows[position].current
    let others = workspace.restingPlacements(on: display, gaps: context.gaps)
      .filter { $0.id != windowID }
    let resized =
      movesItself
      ? []
      : workspace.arrangement(in: display.visibleFrame, gaps: context.gaps)
        .filter { $0.id == windowID }
    return [.placeInPassing(context.moves(toward: others + resized))]
  }

  /// Windows move only when the target changes, not with every step of the pointer. Their moves
  /// are reported back as updates, which `windowUpdated` ignores, since only the dragged window
  /// counts.
  func previewDrop(at location: CGPoint, session: inout DragSession, model: Model) -> [Effect] {
    guard !session.isResize, canFollow(session, model) else { return [] }
    let tiling = context.tiling(of: model.rows)
    let arrival = session.arrival(at: location, in: tiling)
    let duration = previewDuration(session, arrival: arrival, model: model)
    if let arrival {
      return [.preview(session.preview(arrival, in: tiling), over: duration)]
    }
    return [.preview(session.previewMove(at: location, in: tiling), over: duration)]
  }

  /// `animations.drag-preview`, but at once for a preview to or from another display when a
  /// display it touches scrolls, as a drop there is: a scrolling layout's windows out of view
  /// would slide across it.
  private func previewDuration(
    _ session: DragSession, arrival: Arrival?, model: Model
  ) -> Duration {
    let positions = [session.arrival?.position, arrival?.position].compactMap { $0 }
    let touched = positions + session.displays(touchedBy: .back, in: context.tiling(of: model.rows))
    let scrolls = !positions.isEmpty && touched.contains { model.rows[$0].current.scrolls }
    return .milliseconds(scrolls ? 0 : context.config.animations.dragPreview)
  }

  /// The last size the dragged window had counts, then every window, the dragged one included,
  /// goes to its slot. A window that was moved, not resized, onto another tiled window's slot
  /// goes in there, the others making room; over another display, it joins the workspace on
  /// screen there, where the preview showed it, and that display gets the focus; moved anywhere
  /// else, it goes back. The windows slide into their slots over `animations.drop`, those the
  /// `preview` was still moving from where it left them. After a resize they are in their slots
  /// already, but the registry hasn't heard of the last steps made in passing, so an animation
  /// would start them a step back: they are put in place at once, as is a drop that moves a window
  /// out of view or into it (a strip scrolled or shifted), which would slide across the display.
  func drop(
    at location: CGPoint, session: inout DragSession, preview: TransitionSnapshot?,
    model: inout Model
  ) -> [Effect] {
    let windowID = session.windowID
    guard canFollow(session, model) else {
      context.log.info(
        "window dropped - \(context.name(of: windowID)) - on its own display; not tiling it")
      return [.place(preview?.finals ?? [])] + endingEffects(&session, model: &model)
    }
    let frame = context.registry.window(withID: windowID)?.frame
    let drop = session.drop(at: location, frame: frame, in: context.tiling(of: model.rows))
    let positions = session.displays(touchedBy: drop, in: context.tiling(of: model.rows))
    let wasOffView = context.tiling(of: model.rows).offViewWindows
    apply(drop, of: windowID, at: location, model: &model)
    refitAfterResize(session, model: &model)
    session.forgetArrival()
    session.forgetMovePreview()
    let duration = Duration.milliseconds(session.isResize ? 0 : context.config.animations.drop)
    let known = whereKnown(after: session, at: location, preview: preview)
    let offView = wasOffView.union(context.tiling(of: model.rows).offViewWindows)
    return settle(positions, from: known, over: duration, jumping: offView, model: model)
  }

  private func apply(
    _ drop: DragDrop, of windowID: WindowID, at location: CGPoint, model: inout Model
  ) {
    switch drop {
    case .arrive(let arrival):
      let row = model.rows[arrival.position]
      let number = row.number(at: row.currentIndex)
      context.log.info(
        "window dropped - \(context.name(of: windowID)) - onto workspace \(number) on display "
          + "\(arrival.position + 1) at \(Int(location.x)),\(Int(location.y))")
      model.rows.dropWindow(windowID, toNumber: number, at: arrival.place)
      model.rows.focus(model.rows.entries[arrival.position].key)
    case .resize(let position, let frame):
      logDroppedOnItsOwnDisplay(windowID)
      if let area = context.display(for: model.rows.entries[position].key)?.visibleFrame {
        model.rows[position].current.resize(windowID, to: frame, in: area, gaps: context.gaps)
      }
    case .move(let position, let place):
      logDroppedOnItsOwnDisplay(windowID)
      model.rows[position].current.move(windowID, to: place)
    case .back:
      logDroppedOnItsOwnDisplay(windowID)
    }
  }

  /// Where each window is: one the preview was moving where the preview last put it, one moved
  /// with the modifier where the pointer took it (the registry hears of either only later), any
  /// other where the registry has it.
  private func whereKnown(
    after session: DragSession, at location: CGPoint, preview: TransitionSnapshot?
  ) -> (WindowID) -> CGRect? {
    let grabbed = session.grab.flatMap { grab in
      grab.kind == .move ? grab.frame(movedTo: location) : nil
    }
    let registry = context.registry
    return { windowID in
      preview?.frames[windowID] ?? (windowID == session.windowID ? grabbed : nil)
        ?? registry.window(withID: windowID)?.frame
    }
  }

  /// The windows of the displays at `positions` slide from `frame` into their slots; one with no
  /// frame known yet goes straight in, and all go in at once if one of the `offView` windows moves.
  private func settle(
    _ positions: [Int], from frame: (WindowID) -> CGRect?, over duration: Duration,
    jumping offView: Set<WindowID>, model: Model
  ) -> [Effect] {
    let moves = Reconciler.moves(
      toward: positions.flatMap(context.tiling(of: model.rows).restingPlacements(at:)), from: frame)
    let duration = moves.contains { offView.contains($0.id) } ? .zero : duration
    let transition = Transition(handingOver: [], to: moves, from: frame, duration: duration)
    guard duration > .zero, !transition.tracks.isEmpty else {
      return [.place(moves), .reconcile()]
    }
    return [.place(moves.filter { frame($0.id) == nil }), .animate(transition)]
  }

  /// The moves that end a drag: windows the preview moved go back to their slots, so a command
  /// or a workspace switch in the middle of a drag never leaves windows in other windows' slots,
  /// or a display laid out for a window that never came. They go back whatever the registry says:
  /// an animated preview's steps aren't reported back at once.
  /// A resize ended this way leaves no window out of its place either: the view fits the
  /// focused window and the windows go where it puts them.
  func endingEffects(_ session: inout DragSession, model: inout Model) -> [Effect] {
    let tiling = context.tiling(of: model.rows)
    let undo: [Effect] = [.place(session.undoArrival(in: tiling))]
    let unmoved = session.undoMovePreview(in: tiling)
    let refitted = refitAfterResize(session, model: &model)
    guard context.isTiling(model) else { return undo }
    let resting = refitted.map { position in
      context.display(for: model.rows.entries[position].key).map {
        model.rows[position].current.restingPlacements(on: $0, gaps: context.gaps)
      } ?? []
    }
    return undo + [.place(unmoved + (resting ?? []))]
  }

  /// The view, held still while a resize moved the edges, fits the focused window again.
  /// Returns the display whose workspace it is.
  @discardableResult
  private func refitAfterResize(_ session: DragSession, model: inout Model) -> Int? {
    guard session.isResize,
      let position = context.tiling(of: model.rows).onScreenPosition(of: session.windowID)
    else { return nil }
    model.rows[position].current.endResize()
    let workspace = model.rows[position].current
    context.log.info(
      "window resizing stopped - \(context.name(of: session.windowID))"
        + (workspace.scrolls
          ? " - columns \(workspace.layoutStates.strip.widths(of: workspace.windows))" : ""))
    return position
  }

  // MARK: - With the modifier

  func beginGrab(
    _ kind: ModifierGesture.Kind, of windowID: WindowID, at start: CGPoint, model: inout Model
  ) -> (session: DragSession, effects: [Effect])? {
    guard let frame = context.registry.window(withID: windowID)?.frame else { return nil }
    let tiling = context.tiling(of: model.rows)
    let isFloated = model.floats(windowID)
    var session = DragSession(windowID: windowID)
    session.isResize = kind == .resize
    // A tiled window is resized through the layout, which measures from its slot. A window that
    // isn't quite in it (one macOS wouldn't shrink, say) would otherwise seem to have moved both
    // edges, and the layout would ignore every step.
    let slotFrame = kind == .resize && !isFloated ? tiling.slot(of: windowID)?.frame : nil
    var edges = ResizeEdges(grabbedAt: start, in: frame)
    let position = tiling.onScreenPosition(of: windowID)
    if let slotFrame, let position {
      let offView = tiling.offViewWindows
      let others = tiling.restingPlacements(at: position)
        .filter { $0.id != windowID && !offView.contains($0.id) }.map(\.frame)
      edges = edges.towardNeighbours(of: slotFrame, among: others)
    }
    session.grab = ModifierGrab(
      kind: kind, start: start, frame: slotFrame ?? frame, edges: edges, isFloated: isFloated)
    if let position {
      model.rows.focus(model.rows.entries[position].key)
    }
    context.log.info(
      "window \(kind == .move ? "moving" : "resizing") started - \(context.name(of: windowID)) - "
        + "with the modifier")
    return (session, [.focus(windowID)])
  }

  // MARK: - In a gap

  /// The gap between two tiled windows at `location`, on the workspace in view there.
  func gap(at location: CGPoint, model: Model) -> GapGrab? {
    let tiling = context.tiling(of: model.rows)
    guard context.isTiling(model), context.allowsDrag,
      let position = tiling.position(under: location)
    else { return nil }
    return GapGrab(at: location, among: tiling.restingPlacements(at: position))
  }

  /// A drag in a gap resizes the window before it through the layout, as a resize with the
  /// modifier does, but leaves the focus where it is: a divider isn't a window.
  func beginGapGrab(_ gap: GapGrab, at start: CGPoint, model: Model) -> DragSession? {
    guard let slot = context.tiling(of: model.rows).slot(of: gap.windowID) else { return nil }
    var session = DragSession(windowID: gap.windowID)
    session.isResize = true
    session.grab = ModifierGrab(
      kind: .gap, start: start, frame: slot.frame, edges: gap.edge, isFloated: false)
    context.log.info(
      "window resizing started - \(context.name(of: gap.windowID)) - by the gap beside it")
    return session
  }

  // MARK: - With the modifier, or in a gap

  /// A move takes the window along and shows where a drop would put it; a resize of a floated
  /// window resizes it at once, of a tiled window gives the frame for the layout to follow.
  func moveGrab(
    to location: CGPoint, session: inout DragSession, model: Model
  ) -> (effects: [Effect], pendingFrame: CGRect?) {
    guard let grab = session.grab else { return ([], nil) }
    let delta = CGVector(dx: location.x - grab.start.x, dy: location.y - grab.start.y)
    switch grab.kind {
    case .move:
      let origin = grab.frame(movedTo: location).origin
      let carry = Effect.carry(Nudge(id: session.windowID, origin: origin))
      return ([carry] + previewDrop(at: location, session: &session, model: model), nil)
    case .resize, .gap:
      let frame = grab.frame.resizing(grab.edges, by: delta)
      guard grab.isFloated else { return ([], frame) }
      return ([.carryFrame(Placement(id: session.windowID, frame: frame))], nil)
    }
  }

  /// Tiling runs, no slide or swipe, and the dragged window is still tiled on the workspace on
  /// screen on its display.
  private func canFollow(_ session: DragSession, _ model: Model) -> Bool {
    context.isTiling(model) && context.allowsDrag
      && context.tiling(of: model.rows).onScreenPosition(of: session.windowID) != nil
  }

  private func isOverAnotherDisplay(
    _ window: WindowInfo, than position: Int, in rows: DisplayRows
  ) -> Bool {
    DisplayGeometry.display(containing: window.frame, in: context.displays)?.key
      != rows.entries[position].key
  }

  private func logDroppedOnItsOwnDisplay(_ windowID: WindowID) {
    context.log.info(
      "window dropped - \(context.name(of: windowID)) - on its own display; tiling it")
  }

}
