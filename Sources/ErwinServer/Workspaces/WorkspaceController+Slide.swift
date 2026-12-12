import ErwinCore

/// The slide that brings another workspace into view.
extension WorkspaceController {
  /// Makes the workspace at `index` of the focused display current: the current windows slide
  /// out sideways by the width of the visible frame and park, the target's slide in from the
  /// other side, or `instantly` jump there. A `carried` window, already on the target workspace,
  /// travels to its slot there instead, over the others, from another display across the border,
  /// while the display it left closes the gap; that slide takes over from one under way, from
  /// where it has the windows. Focus stays where it is: a command focuses the workspace
  /// afterwards.
  func show(
    _ index: Int, direction: ScrollDirection, instantly: Bool = false,
    carrying carried: SlideCarry? = nil, model: inout Model
  ) -> [Effect] {
    // A slide is still under way only if the command kept it for this carry (`takesOverSlide`).
    let takesOver = carried != nil && !instantly && context.slideUnderWay != nil
    var effects = takesOver ? [] : context.endInteractionEffects(&model)
    let context = takesOver ? context : context.endingInteraction
    // Sync before switching, never after: the target's windows are parked, and a parked frame
    // can overlap a neighbouring display more than this one, which would drop them.
    effects += SyncController(context: context).sync(model: &model).effects
    model.rows = context.rowsRememberingFloatingFrames(model.rows)
    guard let display = context.display(for: model.rows.focusedKey) else {
      model.rows.focused.select(index)
      return effects
    }
    let windows = slideWindows(to: index, on: display, rows: model.rows)
    var plan = slidePlan(windows, to: index, direction: direction, on: display, rows: model.rows)
    if let carried { plan.carry(carried.window, from: carried.source, on: display) }
    if takesOver, let running = context.slideUnderWay {
      plan.takeOver(from: running.frames, finishing: running.finals, on: display)
    }
    model.rows.focused.select(index)
    var transition = plan.transition
    if let source = carried?.source {
      // Read after the sync, so a window it added or dropped there is part of it.
      let slots = context.tiling(of: model.rows).restingPlacements(on: [source.key])
      transition.closeGap(from: context.currentPlacements(of: slots.map(\.id)), to: slots)
    }
    transition.takesOver = takesOver
    transition.canBeTakenOver = !instantly
    if instantly { transition.duration = .zero }
    let request = PictureSlide.Request(
      direction: direction, axis: context.config.workspaces.axis, isCarry: carried != nil,
      isInstant: instantly)
    effects += slideEffects(plan, windows, request, transition, on: display)
    return effects
  }

  /// The slide as `slides.mode` asks for it: pictures where they can be taken and the switch
  /// allows them, else `transition`, the windows sliding; and the ask for the permission.
  private func slideEffects(
    _ plan: SlidePlan, _ windows: PictureSlide.Windows, _ request: PictureSlide.Request,
    _ transition: Transition, on display: DisplayInfo
  ) -> [Effect] {
    let wanted = context.config.slides.mode
    let asking: [Effect] =
      wanted.wantsPermission && !context.canSlidePictures && !request.isInstant
      ? [.askToSlidePictures] : []
    guard wanted.resolved(canTakePictures: context.canSlidePictures) == .pictures,
      let pictures = PictureSlide(
        plan: plan, windows: windows, request: request, scale: context.config.slides.scale,
        on: display)
    else { return [.animate(transition)] + asking }
    return [.slidePictures(pictures, fallback: transition)]
  }

  /// How the windows move when the workspace at `index` comes into view from `direction`: the
  /// current workspace's windows leave from where they are, the target's come in, its floating
  /// ones to where they were.
  func slidePlan(
    to index: Int, direction: ScrollDirection, on display: DisplayInfo, rows: DisplayRows
  ) -> SlidePlan {
    slidePlan(
      slideWindows(to: index, on: display, rows: rows), to: index, direction: direction,
      on: display, rows: rows)
  }

  /// The switch to the workspace at `index` from `direction` as a side of a swipe shown with
  /// pictures; nil where `slides.mode` doesn't get them.
  func pictureSwipeSide(
    to index: Int, direction: ScrollDirection, on display: DisplayInfo, rows: DisplayRows
  ) -> PictureSwipe.Side? {
    guard
      context.config.slides.mode.resolved(canTakePictures: context.canSlidePictures) == .pictures
    else { return nil }
    let windows = slideWindows(to: index, on: display, rows: rows)
    let plan = slidePlan(windows, to: index, direction: direction, on: display, rows: rows)
    let request = PictureSlide.Request(
      direction: direction, axis: context.config.workspaces.axis)
    guard
      let pictures = PictureSlide(
        plan: plan, windows: windows, request: request, scale: context.config.slides.scale,
        on: display)
    else { return nil }
    return PictureSwipe.Side(plan: plan, pictures: pictures)
  }

  private func slidePlan(
    _ windows: PictureSlide.Windows, to index: Int, direction: ScrollDirection,
    on display: DisplayInfo, rows: DisplayRows
  ) -> SlidePlan {
    var plan = SlidePlan(
      to: index, motion: SlideMotion(direction, along: context.config.workspaces.axis),
      leaving: windows.leaving, entering: windows.entering, on: display)
    plan.park(unseen: context.currentPlacements(of: rows.focused.current.hidden), on: display)
    return plan
  }

  /// The windows a switch to the workspace at `index` moves: the current workspace's in view,
  /// from where they are, and the target's, in their slots or, floating, where they were.
  private func slideWindows(
    to index: Int, on display: DisplayInfo, rows: DisplayRows
  ) -> PictureSlide.Windows {
    let row = rows.focused
    // Only windows in view leave: windows out of view in a scrolling layout are parked already.
    let inView = row.current.placements(on: display, gaps: context.gaps).map(\.id)
    return PictureSlide.Windows(
      leaving: context.currentPlacements(of: inView + row.current.shownFloating),
      entering: row[index].placements(on: display, gaps: context.gaps)
        + row[index].floatingPlacements(
          on: display, among: context.displays, current: context.frame(of:)))
  }
}
