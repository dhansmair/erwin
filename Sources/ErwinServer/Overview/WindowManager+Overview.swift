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

  func swiped(_ swipe: VerticalSwipe) {
    guard let overviewPresenter,
      let mode = overviewController.mode(
        for: swipe, canTakePictures: overviewPresenter.canTakePictures)
    else {
      log.debug("swipe skipped - \(swipe) - the overview's swipe is off, or can't take pictures")
      return
    }
    log.info("overview swipe - \(swipe) - \(setOverview(mode))")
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

  func hideOverview(into number: Int?) {
    guard isShowingOverview else { return }
    overviewPresenter?.hide(into: number)
    isShowingOverview = false
  }

  private var overviewController: OverviewController { OverviewController(context: context) }
}
