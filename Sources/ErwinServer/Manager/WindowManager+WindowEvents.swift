import ErwinCore

/// Window events: what each means, then what follows from it.
extension WindowManager {
  func apply(_ event: WindowEvent) {
    let known = registry.window(before: event)
    if case .updated = event {
      mover.windowUpdated()
    } else if case .updatedTogether(let windows) = event {
      for _ in windows { mover.windowUpdated() }
    }
    registry.apply(event)
    let focusLeftBefore = interpreter.previousFocused
    for intent in interpreter.intents(for: event, known: known, displays: displays.displays) {
      apply(intent, known: known)
    }
    noteFocusLeft(since: focusLeftBefore)
  }

  /// `known` is the event's window as it was before the event, while the registry still knew it.
  private func apply(_ intent: WindowEventInterpreter.Intent, known: WindowInfo?) {
    switch intent {
    case .moved(let window, let previous):
      followDrag(of: window, from: previous)
      updateIndicator(afterMoving: window.id)
    case .listsMayHaveChanged:
      reconcile()
    case .focused(let windowID, let isEcho, let previous):
      log.debug(
        "window focused - \(named(windowID)) - "
          + (isEcho ? "erwind's own focus coming back" : "not erwind's own"))
      followFocus(to: windowID, isEcho: isEcho, from: previous)
    case .closed(let windowID):
      log.info(
        "window closed - \(WindowInfo.logName(windowID, known?.id == windowID ? known : nil))")
      forget(windowID)
    case .tabbed(let windowID):
      forget(windowID)
    case .closedWithFocus(let closed):
      focusedWindowClosed(closed)
    case .replaced(let old, let new):
      if drag?.windowID == old { endDrag() }
      forgetMovePreview()
      mover.replace(old, with: new)
      run(tilingController.replace(old, with: new, model: &model))
    }
  }

  /// A window erwind no longer tracks, closed or now a hidden tab: window ids can be reused, and a
  /// new window mustn't inherit an old one's state.
  private func forget(_ windowID: WindowID) {
    if drag?.windowID == windowID { endDrag() }
    forgetMovePreview()
    bookkeeping.forget(windowID)
    rows.forgetDeparture(of: windowID)
    mover.forget(windowID)
  }

  func reconcile(holding held: Set<WindowID> = []) {
    guard isTiling else { return }
    run(tilingController.reconcile(model: &model, holding: held))
  }
}
