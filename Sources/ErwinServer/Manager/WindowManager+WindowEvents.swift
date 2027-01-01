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
    if case .focused(nil) = event {
      let left = interpreter.lastFocused.map { named($0.id) } ?? "none"
      log.debug("window focus lost - \(left) - no window has it now")
    }
    let focusLeftBefore = interpreter.previousFocused
    if case .updated(let window) = event, let known, known.isTileable != window.isTileable {
      log.debug(
        "window \(window.isTileable ? "tileable" : "not tileable") now - \(named(window.id)) - "
          + "kind \(window.kind.rawValue), unlisted \(window.isUnlisted), "
          + "hidden \(window.isHidden), minimized \(window.isMinimized)")
    }
    var shown = model.rows
    for intent in interpreter.intents(for: event, known: known, displays: displays.displays) {
      logLeaving(intent, known: known)
      apply(intent, since: shown)
      shown = Self.shown(after: intent, was: shown, now: model.rows)
    }
    noteFocusLeft(since: focusLeftBefore)
  }

  /// The rows on screen once `intent` is carried out, for the sync after it to retile from. Focus
  /// handed on from a closing window still in the list changes the model only, until the sync
  /// takes the window out: in the strip it moves the view to one never shown, so the rows before
  /// it stay, on the display it focused. Forgetting a window moves none. The other intents move
  /// what they change.
  private static func shown(
    after intent: WindowEventInterpreter.Intent, was shown: DisplayRows, now rows: DisplayRows
  ) -> DisplayRows {
    switch intent {
    case .closedWithFocus:
      var shown = shown
      shown.focus(rows.focusedKey)
      return shown
    case .closed, .tabbed: return shown
    case .moved, .listsMayHaveChanged, .focused, .replaced: return rows
    }
  }

  /// A window that leaves erwind's lists, named from `known`: the event's window as the registry
  /// knew it before the event, since it has forgotten it by now. One it never knew says nothing.
  private func logLeaving(_ intent: WindowEventInterpreter.Intent, known: WindowInfo?) {
    guard known != nil else { return }
    switch intent {
    case .closed(let windowID):
      log.info("window closed - \(WindowInfo.logName(windowID, known))")
    case .tabbed(let windowID):
      log.info("window became a tab - \(WindowInfo.logName(windowID, known))")
    case .moved, .listsMayHaveChanged, .focused, .closedWithFocus, .replaced:
      break
    }
  }

  private func apply(_ intent: WindowEventInterpreter.Intent, since rowsBefore: DisplayRows) {
    switch intent {
    case .moved(let window, let previous):
      followDrag(of: window, from: previous)
      checkWidthLimits(against: window)
      updateIndicator(afterMoving: window.id)
    case .listsMayHaveChanged:
      reconcile(since: rowsBefore)
    case .focused(let windowID, let isEcho, let previous):
      log.debug(
        "window focused - \(named(windowID)) - "
          + (isEcho ? "erwind's own focus coming back" : "not erwind's own"))
      followFocus(to: windowID, isEcho: isEcho, from: previous)
    case .closed(let windowID), .tabbed(let windowID):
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

  func reconcile(since before: DisplayRows? = nil, holding held: Set<WindowID> = []) {
    guard isTiling else { return }
    run(tilingController.reconcile(model: &model, since: before, holding: held))
  }
}
