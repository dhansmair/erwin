import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinProtocol
import ErwinRuntime

extension Response {
  init(_ refusal: Refusal) {
    switch refusal {
    case .message(let text): self = .message(text)
    case .declined(let text): self = .declined(text)
    case .error(let text): self = .error(text)
    }
  }
}

/// What a controller may read besides the model: the windows, the displays and the config, as
/// they are when it runs.
struct ControllerContext {
  let registry: WindowRegistry
  /// In the order erwin numbers them (see `DisplayArrangement`).
  let displays: [DisplayInfo]
  let config: Config
  var log = ErwinLog(category: "manager")
  var isRunning = true
  /// Sliding now, or that a swipe may move.
  var movingWindows: Set<WindowID> = []
  /// A workspace slide under way, which a carry may take over from where it has the windows.
  var slideUnderWay: TransitionSnapshot?
  var dragSession: DragSession?
  /// Sent to another display, their move not reported back yet (see `WindowMover.crossing`).
  var crossingWindows: Set<WindowID> = []
  /// The displays changed and macOS is still moving windows between them.
  var isSettling = false
  var slideDuration = Animator.defaultDuration
  /// Whether a workspace slide can be shown with pictures: erwind has a slide presenter and the
  /// Screen Recording permission.
  var canSlidePictures = false
  var isPrimaryButtonDown = false
  var mouseLocation: CGPoint?
  /// No slide or swipe moves the windows.
  var allowsDrag = true

  var gaps: LayoutGaps { LayoutGaps(config.gaps) }

  func isTiling(_ model: Model) -> Bool { isRunning && model.tilingEnabled }

  var draggedWindow: WindowID? { dragSession?.windowID }

  /// What ends whatever moves the windows, worked out against `model` as it is now: a slide jumps
  /// to its end, a swipe's windows go back where they started, and what a drag's preview moved
  /// goes back to its slot, once the preview has stopped moving it.
  func endInteractionEffects(_ model: inout Model) -> [Effect] {
    guard var session = dragSession else { return [.endSlideOrSwipe] }
    return [.endSlideOrSwipe, .forgetDrag]
      + DragController(context: self).endingEffects(&session, model: &model)
  }

  /// This context once `endInteractionEffects` have run, for a decision that comes after them.
  var endingInteraction: ControllerContext {
    var context = self
    context.movingWindows = []
    context.slideUnderWay = nil
    context.dragSession = nil
    return context
  }

  /// Each window to its parking spot on its workspace's display, keeping its size.
  func parking(_ windowIDs: [WindowID], in rows: DisplayRows) -> Effect {
    let tiling = tiling(of: rows)
    return .place(
      windowIDs.compactMap { windowID in
        registry.window(withID: windowID).flatMap {
          tiling.parkingPlacement(of: windowID, from: $0.frame)
        }
      })
  }

  /// The displays' slots and parking spots, for `rows`.
  func tiling(of rows: DisplayRows) -> TilingSnapshot {
    TilingSnapshot(rows: rows, displays: displays, gaps: gaps)
  }

  /// `#<id> (<app>)`, for the log.
  func name(of windowID: WindowID) -> String {
    WindowInfo.logName(windowID, registry.window(withID: windowID))
  }

  func frame(of windowID: WindowID) -> CGRect? {
    registry.window(withID: windowID)?.frame
  }

  func currentPlacements(of windowIDs: [WindowID]) -> [Placement] {
    windowIDs.compactMap { windowID in
      frame(of: windowID).map { Placement(id: windowID, frame: $0) }
    }
  }

  /// `rows`, remembering where their floating windows on screen are, before any of their
  /// workspaces leaves the screen. A window a slide under way is moving is somewhere on its way,
  /// so where it was remembered stays.
  func rowsRememberingFloatingFrames(_ rows: DisplayRows) -> DisplayRows {
    tiling(of: rows)
      .rowsRememberingFloatingFrames { slideUnderWay?.frames[$0] == nil ? frame(of: $0) : nil }
  }

  /// The frames of the focused display's current workspace (`Workspace.arrangement`): its
  /// slots, and off the display for windows out of view.
  func focusedArrangement(in rows: DisplayRows) -> [Placement] {
    guard let display = display(for: rows.focusedKey) else { return [] }
    return rows.focused.current.arrangement(in: display.visibleFrame, gaps: gaps)
  }

  /// The windows of the focused display's current workspace going from `before` to `after`,
  /// taking `duration` (a slide's for `nil`); `nil` if none of them moves.
  func retile(
    from before: [Placement], to after: [Placement], in rows: DisplayRows, over duration: Duration?
  ) -> Transition? {
    guard let display = display(for: rows.focusedKey) else { return nil }
    let retile = Transition(retiling: before, to: after, on: display, duration: duration)
    return retile.tracks.isEmpty ? nil : retile
  }

  /// The windows slide from `before` into `after`, taking `duration`; with nothing to slide, they
  /// are put in place.
  func retiling(
    from before: [Placement], to after: [Placement], in rows: DisplayRows, over duration: Duration
  ) -> Effect {
    retile(from: before, to: after, in: rows, over: duration).map(Effect.animate) ?? .reconcile()
  }

  func display(for key: DisplayKey) -> DisplayInfo? {
    displays.first { $0.key == key }
  }

  func screenNotice(_ text: String, on key: DisplayKey) -> [Effect] {
    guard let display = display(for: key) else {
      log.info("screen notice skipped - \(text) - the display is not connected")
      return []
    }
    return [.showScreenNotice(text, over: display.visibleFrame)]
  }

  func moves(toward desired: [Placement]) -> [Placement] {
    Reconciler.moves(toward: desired) { registry.window(withID: $0)?.frame }
  }

  func isInPlace(_ placement: Placement) -> Bool {
    moves(toward: [placement]).isEmpty
  }
}
