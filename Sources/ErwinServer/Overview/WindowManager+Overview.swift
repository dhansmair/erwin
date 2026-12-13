import CoreGraphics
import ErwinCore
import ErwinProtocol

/// `erwin overview` and what the user does in the overview. `OverviewController` decides.
extension WindowManager {
  /// `workspace focus` while the overview is shown moves the current workspace in it rather than
  /// closing it.
  func switchWorkspaceInOverview(
    _ target: WorkspaceTarget, within scope: StepScope = .display
  ) -> Response {
    if let failure = beginCommand(keepingOverview: true) { return failure }
    guard var selection = overviewSelection else { return .error("the overview isn't shown") }
    let response = respond { () throws(Refusal) in
      try overviewController.switchWorkspace(
        target, within: scope, selection: &selection, model: &model)
    }
    if isShowingOverview { overviewSelection = selection }
    return response
  }

  package func setOverview(_ mode: OverviewMode) -> Response {
    let action: OverviewController.Action
    do {
      action = try overviewController.action(
        for: mode, isShown: isOverviewOnScreen, swipe: overviewSwipe)
    } catch {
      return Response(error)
    }
    switch action {
    case .show:
      guard let overviewPresenter else { return .error(Self.noOverview) }
      if let failure = beginCommand() { return failure }
      let canTakePictures = overviewPresenter.canTakePictures
      let stackingOrder = stackingOrder
      return respond {
        overviewController.show(
          model: model, canTakePictures: canTakePictures, stackingOrder: stackingOrder)
      }
    case .hide:
      if let selected = overviewSelection?.selected { return close(into: selected) }
      return respond { overviewController.hide() }
    case .settleShown(let swipe):
      handOverOverview(to: .showingOverview(newSelection, nil))
      return respond { overviewController.settleShown(swipe) }
    }
  }

  /// A swipe up opening the overview is a command, as `overview show` is.
  func beginOverviewSwipe(_ direction: VerticalSwipe) {
    guard let overviewPresenter,
      let (swipe, decision) = overviewController.beginSwipe(
        direction, isShown: isShowingOverview,
        canTakePictures: overviewPresenter.canTakePictures,
        stackingOrder: direction == .upward && !isShowingOverview ? stackingOrder : [],
        model: model)
    else {
      log.debug("overview swipe skipped - \(direction) - off, or the other way")
      return
    }
    if swipe.isOpening, let failure = beginCommand() {
      log.info("overview swipe skipped - \(failure)")
      return
    }
    if !swipe.isOpening, let selected = overviewSelection?.selected {
      // The swipe closes into the current workspace: the selected one becomes it first.
      log.info("overview swipe switching - workspace \(selected) - selected")
      _ = switchWorkspaceInOverview(.number(selected))
    }
    if let failure = run(decision.effects).actionFailure {
      log.warning("overview swipe failed - \(direction) - \(failure)")
      return
    }
    if isShowingOverview {
      handOverOverview(to: .swipingOverview(swipe))
    } else {
      overviewSwipe = swipe
    }
    log.info("\(decision.summary ?? "overview swipe") - \(direction)")
  }

  /// Each move only redraws erwind's own panels, so it needs no pacing.
  func moveOverviewSwipe(to travel: Double) {
    guard var swipe = overviewSwipe else { return }
    let effect = overviewController.moveSwipe(&swipe, travel: travel)
    overviewSwipe = swipe
    run([effect])
  }

  func endOverviewSwipe(velocity: Double) {
    guard let swipe = overviewSwipe else { return }
    let (isShown, decision) = overviewController.endSwipe(swipe, velocity: velocity)
    if isShown {
      handOverOverview(to: .showingOverview(newSelection, nil))
    } else {
      overviewSwipe = nil
    }
    log.info("overview swipe ended - \(decision.summary ?? "")")
    run(decision.effects)
  }

  /// The pointer moved; while the overview is shown, a clear move selects the card under it.
  /// During a swipe, which moves the border or scrolls the bordered card, it selects nothing.
  func overviewPointerMoved(to location: CGPoint) {
    guard var selection = overviewSelection else { return }
    guard overviewRowSwipe == nil, overviewViewSwipe == nil else {
      selection.notePointer(at: location)
      overviewSelection = selection
      return
    }
    let effect = overviewController.movePointer(to: location, selection: &selection)
    overviewSelection = selection
    if let effect { run([effect]) }
  }

  /// A swipe along the workspaces while the overview is shown.
  func beginOverviewRowSwipe(at location: CGPoint) {
    guard let selection = overviewSelection,
      let swipe = overviewController.beginRowSwipe(
        at: location, selection: selection, model: &model)
    else {
      log.debug("overview swipe skipped - along the workspaces - off, or one workspace")
      return
    }
    overviewRowSwipe = swipe
  }

  /// Each move only redraws erwind's own panels, so it needs no pacing.
  func moveOverviewRowSwipe(to offset: Double) {
    guard var swipe = overviewRowSwipe else { return }
    let effect = overviewController.moveRowSwipe(&swipe, offset: offset)
    overviewRowSwipe = swipe
    run([effect])
  }

  /// A switch at the end is a command, as `workspace focus` is.
  func endOverviewRowSwipe(velocity: Double) {
    guard let swipe = overviewRowSwipe else { return }
    overviewRowSwipe = nil
    if let failure = beginCommand(keepingOverview: true) {
      log.warning("overview swipe failed - \(failure)")
      abandonSelection()
      return
    }
    guard var selection = overviewSelection else { return }
    let decision = overviewController.endRowSwipe(
      swipe, velocity: velocity, selection: &selection, model: &model)
    overviewSelection = selection
    log.info("overview swipe ended - along the workspaces - \(decision.summary ?? "stayed")")
    run(decision.effects)
  }

  func abandonOverviewRowSwipe() {
    guard overviewRowSwipe != nil else { return }
    overviewRowSwipe = nil
    abandonSelection()
  }

  /// The border goes back to the current workspaces.
  private func abandonSelection() {
    guard var selection = overviewSelection else { return }
    let decision = overviewController.abandonRowSwipe(selection: &selection, model: model)
    overviewSelection = selection
    run(decision.effects)
  }

  /// Ends a swipe of the overview early, closing it back out to the current workspaces.
  func abandonOverviewSwipe() {
    guard let swipe = overviewSwipe else { return }
    overviewSwipe = nil
    run(overviewController.abandonSwipe(swipe).effects)
  }

  /// Starts listening to the overview, if there is one. Subscribes once, like the pointer.
  func startOverview() {
    guard let overviewPresenter, overviewPump == nil else { return }
    let events = overviewPresenter.events
    overviewPump = Task { [weak self] in
      for await event in events {
        self?.apply(event)
      }
    }
  }

  func apply(_ event: OverviewEvent) {
    guard isOverviewOnScreen else {
      log.info("overview event skipped - \(event) - the overview isn't shown")
      return
    }
    log.info("overview event - \(event)")
    switch event {
    case .picked(let number):
      _ = close(into: number)
    case .dismissed:
      run(overviewController.hide().effects)
    case .confirmed:
      _ = setOverview(.hide)
    }
  }

  static let noOverview = "erwind has no overview"

  /// Closes the overview into the card of `number`, which comes into view behind it. Into the
  /// card first: a command's start closes the overview back out.
  private func close(into number: Int) -> Response {
    hideOverview(into: number)
    if let failure = beginCommand() {
      log.warning("overview closing failed - into workspace \(number) - \(failure)")
      return failure
    }
    holdsWorkspaceNotice = true
    defer { holdsWorkspaceNotice = false }
    return respond { overviewController.pick(number, model: &model) }
  }

  /// Nothing selected yet: the pointer must first move clearly from where it is now.
  private var newSelection: OverviewSelection {
    overviewController.selection(model: model, anchor: pointer?.location ?? .zero)
  }

  /// Returns why it couldn't be shown.
  func showOverview(_ scene: OverviewScene) -> String? {
    guard let overviewPresenter else { return Self.noOverview }
    overviewPresenter.show(scene)
    overviewSelection = newSelection
    return nil
  }

  /// Closes the overview, or ends its swipe, closing it.
  func hideOverview(into number: Int?) {
    guard isOverviewOnScreen else { return }
    overviewPresenter?.hide(into: number)
    overviewSelection = nil
    overviewSwipe = nil
  }

  /// Returns why it couldn't: erwind has no overview.
  func stepOverview(_ step: Effect.OverviewStep) -> String? {
    guard let overviewPresenter else { return Self.noOverview }
    switch step {
    case .prepare(let scene):
      overviewPresenter.prepare(scene)
    case .track(let progress):
      overviewPresenter.track(progress)
    case .settle(let motion):
      overviewPresenter.settle(motion)
    case .refresh(let scene):
      overviewPresenter.refresh(scene)
    case .highlight(let position, let display):
      overviewPresenter.highlight(position, on: display)
    case .select(let number):
      overviewPresenter.select(number)
    case .scrollCard(let number, let offset, let isSettling):
      overviewPresenter.scrollCard(number, to: offset, isSettling: isSettling)
    }
    return nil
  }

  private var overviewController: OverviewController { OverviewController(context: context) }

  /// Read only when the overview opens: the shown overview keeps its windows' order.
  private var stackingOrder: [WindowID] { stacking?.appWindowsFrontToBack ?? [] }
}
