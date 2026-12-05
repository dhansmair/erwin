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
    let decision =
      switch event {
      case .picked(let number): overviewController.pick(number, model: &model)
      case .dismissed: overviewController.hide()
      }
    run(decision.effects)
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
