import CoreGraphics
import ErwinCore
import ErwinProtocol

/// `erwin overview` and what the user does in the overview. `OverviewController` decides.
extension WindowManager {
  package func setOverview(_ mode: OverviewMode) -> Response {
    let action: OverviewController.Action
    do {
      action = try overviewController.action(for: mode, isShown: isShowingOverview)
    } catch {
      return Response(error)
    }
    switch action {
    case .show:
      if let failure = beginCommand() { return failure }
      return respond { overviewController.show(model: model) }
    case .hide:
      return respond { overviewController.hide() }
    }
  }

  /// A swipe up opening the overview is a command, as `overview show` is.
  func beginOverviewSwipe(_ direction: VerticalSwipe, at location: CGPoint) {
    guard let overviewPresenter,
      let (swipe, decision) = overviewController.beginSwipe(
        direction, at: location, isShown: isShowingOverview,
        canTakePictures: overviewPresenter.canTakePictures, model: model)
    else {
      log.debug("overview swipe skipped - \(direction) - off, no pictures, or the other way")
      return
    }
    if swipe.isOpening, let failure = beginCommand() {
      log.info("overview swipe skipped - \(failure)")
      return
    }
    isShowingOverview = false
    overviewSwipe = swipe
    log.info("\(decision.summary ?? "overview swipe") - \(direction)")
    run(decision.effects)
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
    let (outcome, decision) = overviewController.endSwipe(swipe, velocity: velocity)
    overviewSwipe = nil
    if outcome == .shown { isShowingOverview = true }
    log.info("overview swipe ended - \(outcome) - \(decision.summary ?? "")")
    run(decision.effects)
    guard case .picked(let number) = outcome else { return }
    if let failure = beginCommand() {
      log.warning("overview pick failed - workspace \(number) - \(failure)")
      return
    }
    run(overviewController.pick(number, model: &model).effects)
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
    guard isShowingOverview else {
      log.info("overview event skipped - \(event) - the overview isn't shown")
      return
    }
    log.info("overview event - \(event)")
    switch event {
    case .picked(let number):
      // Into the card first: a command's start closes the overview back out.
      hideOverview(into: number)
      if let failure = beginCommand() {
        log.warning("overview pick failed - workspace \(number) - \(failure)")
        return
      }
      run(overviewController.pick(number, model: &model).effects)
    case .dismissed:
      run(overviewController.hide().effects)
    }
  }

  /// Returns why it couldn't be shown.
  func showOverview(_ scene: OverviewScene) -> String? {
    guard let overviewPresenter else { return "erwind has no overview" }
    do {
      try overviewPresenter.show(scene)
    } catch {
      log.warning("overview showing failed - \(error.description)")
      return error.description
    }
    isShowingOverview = true
    return nil
  }

  /// Closes the overview, or ends its swipe, closing it.
  func hideOverview(into number: Int?) {
    guard isShowingOverview || overviewSwipe != nil else { return }
    overviewPresenter?.hide(into: number)
    isShowingOverview = false
    overviewSwipe = nil
  }

  /// Returns why the overview couldn't get ready for a swipe.
  func followOverview(_ step: Effect.OverviewStep) -> String? {
    guard let overviewPresenter else { return "erwind has no overview" }
    switch step {
    case .prepare(let scene):
      do {
        try overviewPresenter.prepare(scene)
      } catch {
        log.warning("overview preparing failed - \(error.description)")
        return error.description
      }
    case .track(let progress, let target):
      overviewPresenter.track(progress, into: target)
    case .settle(let motion, let target):
      overviewPresenter.settle(motion, into: target)
    }
    return nil
  }

  private var overviewController: OverviewController { OverviewController(context: context) }
}
